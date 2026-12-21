import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/formato_fecha.dart';
import '../../models/miembro.dart';
import '../../repositories/miembro_repository.dart';
import '../../services/autenticacion_service.dart';
import '../../services/foto_perfil_service.dart';
import '../../widgets/toast_unisono.dart';
import 'componentes_perfil.dart';
import 'enlaces_perfil.dart';

enum _Dato {
  nombre('Nombre'),
  apellido('Apellido'),
  fecha('Cumpleaños'),
  telefono('Teléfono');

  const _Dato(this.titulo);
  final String titulo;
}

class EditarPerfilScreen extends StatefulWidget {
  const EditarPerfilScreen({super.key, required this.miembro});
  final Miembro miembro;
  @override
  State<EditarPerfilScreen> createState() => _EditarPerfilScreenState();
}

class _EditarPerfilScreenState extends State<EditarPerfilScreen> {
  late Miembro m = widget.miembro;
  bool ocupado = false;
  Future<void> guardar(Future<Miembro?> Function(Miembro) cambio) async {
    if (ocupado) return;
    setState(() => ocupado = true);
    final repo = context.read<MiembroRepository>();
    try {
      final actual = await repo.fetchById(m.id);
      if (actual == null || actual.uid != m.uid) {
        throw StateError('El perfil cambió');
      }
      if (!mounted) return;
      final nuevo = await cambio(actual);
      if (nuevo == null) return;
      await repo.actualizar(m.id, nuevo);
      if (mounted) setState(() => m = nuevo);
    } catch (_) {
      if (mounted) {
        mostrarToast(
            context, 'No se pudo guardar el cambio. Inténtalo de nuevo.',
            tipo: TipoToast.error);
      }
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> foto() async {
    final uid = context.read<AutenticacionService>().usuarioActual?.uid;
    if (uid == null || uid != m.uid || ocupado) return;
    final servicio = context.read<FotoPerfilService>();
    try {
      setState(() => ocupado = true);
      final url = await servicio.elegirYSubir(uid);
      if (mounted && url != null) {
        ocupado = false;
        await guardar((actual) async => actual.copyWith(fotoUrl: url));
      }
    } catch (_) {
      if (mounted) {
        mostrarToast(context, 'No se pudo subir tu foto',
            tipo: TipoToast.error);
      }
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> editar(_Dato dato, String inicial) async {
    final clave = GlobalKey<FormState>();
    var texto = inicial;
    DateTime? fecha;
    final esFecha = dato == _Dato.fecha;
    final resultado = await hojaPerfil<String>(
        context,
        Builder(
            builder: (ctx) => Form(
                key: clave,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 16,
                    children: [
                      Text(dato.titulo,
                          style: Theme.of(ctx).textTheme.titleLarge),
                      TextFormField(
                          autofocus: true,
                          initialValue: inicial,
                          keyboardType: esFecha
                              ? TextInputType.datetime
                              : dato == _Dato.telefono
                                  ? TextInputType.phone
                                  : TextInputType.name,
                          decoration: InputDecoration(
                              labelText: esFecha ? 'Día/mes/año' : dato.titulo),
                          onChanged: (v) => texto = v.trim(),
                          validator: (v) {
                            if (dato == _Dato.nombre && texto.isEmpty) {
                              return 'Falta tu nombre';
                            }
                            fecha = null;
                            if (esFecha && texto.isNotEmpty) {
                              if (!RegExp(r'^\d{1,2}/\d{1,2}/\d{4}$')
                                  .hasMatch(texto)) {
                                return 'Usa el formato día/mes/año';
                              }
                              final partes = texto
                                  .split('/')
                                  .map(int.tryParse)
                                  .whereType<int>()
                                  .toList();
                              if (partes.length != 3 ||
                                  partes[2] < 1920 ||
                                  partes[2] > DateTime.now().year) {
                                return 'Usa el formato día/mes/año';
                              }
                              final f =
                                  DateTime(partes[2], partes[1], partes[0]);
                              if (f.day != partes[0] ||
                                  f.month != partes[1] ||
                                  f.isAfter(DateTime.now())) {
                                return 'Revisa la fecha';
                              }
                              fecha = f;
                            }
                            return null;
                          }),
                      FilledButton(
                          onPressed: () {
                            if (clave.currentState!.validate()) {
                              Navigator.pop(ctx, texto);
                            }
                          },
                          child: const Text('Guardar'))
                    ]))));
    if (!mounted || resultado == null || resultado == inicial) return;
    await guardar((a) async => Miembro(
        id: a.id,
        uid: a.uid,
        nombre: dato == _Dato.nombre ? resultado : a.nombre,
        apellido: dato == _Dato.apellido ? resultado : a.apellido,
        telefono: dato == _Dato.telefono
            ? (resultado.isEmpty ? null : resultado)
            : a.telefono,
        fechaNacimiento: esFecha ? fecha : a.fechaNacimiento,
        roles: a.roles,
        instrumento: a.instrumento,
        nivelInstrumento: a.nivelInstrumento,
        ordenInstrumento: a.ordenInstrumento,
        fotoUrl: a.fotoUrl,
        fcmToken: a.fcmToken));
  }

  @override
  Widget build(BuildContext context) {
    final f = m.fechaNacimiento;

    final cambiar = ocupado ? null : foto;
    Widget fila(IconData icon, _Dato dato, String valor, {String? mostrar}) =>
        FilaPerfil(
            icon, dato.titulo, ocupado ? null : () => editar(dato, valor),
            valor: mostrar ?? valor, acento: Acento.azul);
    return PaginaPerfil('Mi perfil', [
      Column(children: [
        Stack(children: [
          AvatarPerfil(m, lado: 96),
          Positioned(
              bottom: 0,
              right: 0,
              child: IconButton.filled(
                  onPressed: cambiar,
                  icon: const Icon(Icons.photo_camera_outlined, size: 19)))
        ]),
        TextButton(
            onPressed: cambiar,
            child: Text(ocupado ? 'Guardando…' : 'Cambiar foto'))
      ]),
      GrupoPerfil('DATOS', [
        fila(Icons.person_outline, _Dato.nombre, m.nombre),
        fila(Icons.badge_outlined, _Dato.apellido, m.apellido),
        fila(Icons.cake_outlined, _Dato.fecha,
            f == null ? '' : '${f.day}/${f.month}/${f.year}',
            mostrar: f == null ? null : '${f.day} de ${meses[f.month - 1]}'),
        fila(Icons.phone_outlined, _Dato.telefono, m.telefono ?? '')
      ]),
      const CuentaPerfil()
    ]);
  }
}

class CuentaPerfil extends StatelessWidget {
  const CuentaPerfil({super.key});
  Future<void> recuperar(BuildContext context, String correo) async {
    try {
      await context
          .read<AutenticacionService>()
          .recuperarContrasena(email: correo);
      if (context.mounted) {
        mostrarToast(context, 'Revisa tu correo para cambiar la contraseña');
      }
    } catch (_) {
      if (context.mounted) {
        mostrarToast(context, 'No se pudo enviar el correo',
            tipo: TipoToast.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final correo = context.read<AutenticacionService>().usuarioActual?.email;
    if (correo == null || correo.isEmpty) return const SizedBox.shrink();
    return GrupoPerfil('CUENTA', [
      FilaPerfil(Icons.email_outlined, 'Correo', null, valor: correo),
      if (proveedor(context) == 'Correo')
        FilaPerfil(Icons.lock_outline, 'Cambiar contraseña',
            () => recuperar(context, correo))
    ]);
  }
}
