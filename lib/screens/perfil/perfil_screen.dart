import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/firestore/repositorio.dart';
import '../../core/theme/app_theme.dart';
import '../../models/actividad.dart';
import '../../models/cancion.dart';
import '../../models/ejercicio.dart';
import '../../models/equipo.dart';
import '../../models/miembro.dart';
import '../../services/autenticacion_service.dart';
import '../../services/conectividad_service.dart';
import '../../services/preferencias_service.dart';
import '../ejercicios/ejercicios_screen.dart';
import '../equipo/equipo_screen.dart';
import '../notas/mis_notas_screen.dart';
import 'acerca_de_screen.dart';
import 'apariencia_screen.dart';
import 'lectura_canciones_screen.dart';
import 'componentes_perfil.dart';
import 'editar_perfil_screen.dart';
import 'instrumentos_voz_screen.dart';
import 'enlaces_perfil.dart';
import 'resumen_perfil.dart';

class PerfilScreen extends StatelessWidget {
  const PerfilScreen({super.key});
  StreamProvider<List<T>?> _datos<T>() => StreamProvider<List<T>?>(
      initialData: null,
      create: (ctx) =>
          ctx.read<Repositorio<T>?>()?.watchAll() ?? const Stream.empty(),
      catchError: (_, e) => null);
  @override
  Widget build(BuildContext context) => MultiProvider(providers: [
        _datos<Actividad>(),
        _datos<Miembro>(),
        _datos<Cancion>(),
        _datos<Ejercicio>(),
        FutureProvider<String?>(
            initialData: null,
            create: (_) => versionInstalada(),
            catchError: (_, e) => null)
      ], child: const _Contenido());
}

class _Contenido extends StatelessWidget {
  const _Contenido();
  @override
  Widget build(BuildContext context) {
    final uid = context.read<AutenticacionService>().usuarioActual?.uid;
    final equipo = context.watch<Equipo>();
    final integrantes = context.watch<List<Miembro>?>();
    final m = uid == null
        ? null
        : integrantes?.where((m) => m.uid == uid).firstOrNull;
    final lideres = integrantes
        ?.where((s) => s.roles.contains(RolMiembro.lider))
        .map((s) => s.uid)
        .toSet();
    final pendientes = uid == null
        ? 0
        : context
                .watch<List<Ejercicio>?>()
                ?.where((e) =>
                    lideres?.contains(e.autorUid) == true &&
                    !e.completadoPor(uid))
                .length ??
            0;
    final p = context.watch<PreferenciasService>();
    final version = context.watch<String?>();
    final c = Theme.of(context).colorScheme;
    final editar = m == null
        ? null
        : () => abrirPerfil(context, EditarPerfilScreen(miembro: m));
    final tema = switch (p.temaModo) {
      ThemeMode.dark => 'Oscuro',
      ThemeMode.light => 'Claro',
      ThemeMode.system => 'Sistema'
    };
    Widget musica(IconData icon, Acento color, String titulo, String valor,
            Widget destino) =>
        Expanded(
            child: CajaPerfil(InkWell(
                onTap: () => abrirPerfil(context, destino),
                child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 6,
                        children: [
                          color.icono(context, icon, lado: 34),
                          Text(titulo,
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w800)),
                          if (valor.isNotEmpty)
                            Text(valor,
                                style: TextStyle(
                                    fontSize: 12, color: c.onSurfaceVariant))
                        ])))));
    return Scaffold(
        body: SingleChildScrollView(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
          ResumenPerfil(
              yo: m,
              equipo: equipo.nombre,
              actividades: context.watch<List<Actividad>?>(),
              canciones: context.watch<List<Cancion>?>(),
              editar: editar),
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 30),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 22,
                  children: [
                    Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 10,
                        children: [
                          const Text('Tu música',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w800)),
                          IntrinsicHeight(
                              child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  spacing: 10,
                                  children: [
                                if (m != null)
                                  musica(
                                      Icons.music_note_rounded,
                                      Acento.azul,
                                      'Instrumentos y voz',
                                      [
                                        m.instrumento,
                                        m.nivelInstrumento?.nombreVisible
                                      ].whereType<String>().join(' · '),
                                      InstrumentosVozScreen(miembro: m)),
                                musica(
                                    Icons.fitness_center,
                                    Acento.naranja,
                                    'Ejercicios',
                                    pendientes > 0
                                        ? '$pendientes del líder'
                                        : 'Practicar',
                                    const EjerciciosScreen())
                              ]))
                        ]),
                    GrupoPerfil('EQUIPO', [
                      FilaPerfil(Icons.groups_outlined, 'Mi equipo',
                          () => abrirPerfil(context, const EquipoScreen()),
                          acento: Acento.azul,
                          valor: integrantes == null || integrantes.isEmpty
                              ? null
                              : integrantes.length == 1
                                  ? '1 integrante'
                                  : '${integrantes.length} integrantes')
                    ]),
                    GrupoPerfil('PREFERENCIAS', [
                      FilaPerfil(
                          Icons.menu_book_outlined,
                          'Lectura de canciones',
                          () => abrirPerfil(
                              context, const LecturaCancionesScreen()),
                          acento: Acento.azul,
                          valor:
                              '${(p.escalaTextoCancion * 100).round()} % · acordes ${p.mostrarAcordes ? "sí" : "no"}'),
                      FilaPerfil(Icons.palette_outlined, 'Apariencia',
                          () => abrirPerfil(context, const AparienciaScreen()),
                          acento: Acento.violeta, valor: tema),
                      FilaPerfil(Icons.sticky_note_2_outlined, 'Mis notas',
                          () => abrirPerfil(context, const MisNotasScreen()),
                          acento: Acento.naranja)
                    ]),
                    GrupoPerfil('CUENTA Y AYUDA', [
                      if (context
                              .read<AutenticacionService>()
                              .usuarioActual
                              ?.email
                              ?.isNotEmpty ==
                          true)
                        FilaPerfil(
                            Icons.manage_accounts_outlined,
                            'Cuenta y acceso',
                            () => abrirPerfil(
                                context,
                                const PaginaPerfil(
                                    'Cuenta y acceso', [CuentaPerfil()])),
                            valor: proveedor(context)),
                      FilaPerfil(
                          Icons.help_outline,
                          'Ayuda y sugerencias',
                          () => abrirEnlace(
                              context, Uri.parse('$proyecto/issues')),
                          acento: Acento.naranja),
                      FilaPerfil(Icons.favorite_border,
                          'Invitar a otra iglesia', () => compartir(context),
                          acento: Acento.rojo),
                      FilaPerfil(Icons.info_outline, 'Acerca de Unísono',
                          () => abrirPerfil(context, const AcercaDeScreen()),
                          valor: version == null ? null : 'v$version')
                    ]),
                    SizedBox(
                        height: 52,
                        child: OutlinedButton.icon(
                            onPressed: () => _mostrarCerrarSesion(context),
                            style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 52),
                                foregroundColor: const Color(0xffc9344f),
                                side:
                                    const BorderSide(color: Color(0xfff2c9d1)),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16))),
                            icon: const Icon(Icons.logout),
                            label: const Text('Cerrar sesión'))),
                    Text(
                        'Hecho con ♥ para los grupos de alabanza · Código abierto',
                        textAlign: TextAlign.center,
                        style:
                            TextStyle(fontSize: 12, color: c.onSurfaceVariant))
                  ]))
        ])));
  }
}

/// Hoja de confirmación antes de cerrar sesión de verdad — reemplaza la
/// acción directa de antes. El color rojo del botón principal y el
/// checkbox apagado por defecto son a propósito: cerrar sesión siempre
/// se puede deshacer entrando de nuevo, pero borrar lo descargado no.
Future<void> _mostrarCerrarSesion(BuildContext context) async {
  final equipo = context.read<Equipo>().nombre;
  final enLinea = context.read<ConectividadService>().watchEnLinea();
  final autenticacion = context.read<AutenticacionService>();
  final borrarDescargas = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _HojaCerrarSesion(equipo: equipo, enLinea: enLinea),
  );
  if (borrarDescargas == null) return;
  await autenticacion.cerrarSesion();
  if (borrarDescargas) {
    try {
      await FirebaseFirestore.instance.clearPersistence();
    } catch (_) {
      // Cerrar sesión ya ocurrió — lo importante. Si esto falla (por
      // ejemplo porque algún listener de Firestore no terminó de
      // cerrarse todavía), lo descargado simplemente queda donde estaba.
    }
  }
}

class _HojaCerrarSesion extends StatefulWidget {
  const _HojaCerrarSesion({required this.equipo, required this.enLinea});

  final String equipo;
  final Stream<bool> enLinea;

  @override
  State<_HojaCerrarSesion> createState() => _HojaCerrarSesionState();
}

class _HojaCerrarSesionState extends State<_HojaCerrarSesion> {
  bool _borrarDescargas = false;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final avisos = ColoresAviso.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: avisos.peligroSuave,
              child: const Icon(Icons.logout, color: AppTheme.peligro),
            ),
            const SizedBox(height: 16),
            Text(
              '¿Cerrar sesión?',
              style: tema.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Dejarás de recibir los cambios de ${widget.equipo} en este '
              'celular hasta que vuelvas a entrar.',
              style: TextStyle(color: tema.colorScheme.onSurfaceVariant),
            ),
            StreamBuilder<bool>(
              stream: widget.enLinea,
              builder: (context, snapshot) {
                if (snapshot.data != false) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: avisos.ambarSuave,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.wifi_off,
                            size: 18, color: avisos.ambarTexto),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'No tienes conexión. Lo que cambiaste sin internet '
                            'puede no haberse enviado todavía.',
                            style: TextStyle(
                                fontSize: 13, color: avisos.ambarTexto),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _borrarDescargas,
              onChanged: (valor) =>
                  setState(() => _borrarDescargas = valor ?? false),
              title: const Text('Borrar también las alabanzas descargadas'),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFC9344F)),
                onPressed: () => Navigator.of(context).pop(_borrarDescargas),
                child: const Text('Cerrar sesión'),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    );
  }
}
