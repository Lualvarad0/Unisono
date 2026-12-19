import 'package:app_alabanzas/models/bloque_setlist.dart';
import 'package:app_alabanzas/core/firestore/equipo_collections.dart';
import 'package:app_alabanzas/core/firestore/firestore_repository.dart';
import 'package:app_alabanzas/services/conectividad_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/artista.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/ejercicio.dart';
import 'package:app_alabanzas/models/equipo.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/models/nota.dart';
import 'package:app_alabanzas/models/ritmo.dart';
import 'package:app_alabanzas/repositories/actividad_repository.dart';
import 'package:app_alabanzas/repositories/artista_repository.dart';
import 'package:app_alabanzas/repositories/cancion_repository.dart';
import 'package:app_alabanzas/repositories/ejercicio_repository.dart';
import 'package:app_alabanzas/repositories/equipo_repository.dart';
import 'package:app_alabanzas/repositories/favorita_repository.dart';
import 'package:app_alabanzas/repositories/miembro_repository.dart';
import 'package:app_alabanzas/repositories/nota_repository.dart';
import 'package:app_alabanzas/repositories/ritmo_repository.dart';
import 'package:app_alabanzas/repositories/usuario_equipo_repository.dart';
import 'package:app_alabanzas/screens/acceso/elegir_equipo_screen.dart';
import 'package:app_alabanzas/screens/contenido/principal_shell_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/notificaciones_service.dart';
import 'package:app_alabanzas/widgets/espera_con_aviso.dart';

/// Entre Splash y el resto de la app: resuelve a qué equipo pertenece
/// esta cuenta (`usuarioEquipo/{uid}`) y recién ahí arma los providers
/// del contenido (repertorio, setlists, equipo, notas, ejercicios), ya
/// apuntando a las subcolecciones de ESE equipo — antes de esto no hay
/// forma de saber qué `equipoId` usar, porque son repositorios por
/// equipo, no globales (ver `core/firestore/equipo_collections.dart`).
///
/// Si la cuenta todavía no está vinculada a ningún equipo, pasa por
/// `ElegirEquipoScreen` (crear uno nuevo o unirse con un código) antes
/// de seguir.
class ResolverEquipoScreen extends StatefulWidget {
  const ResolverEquipoScreen({super.key});

  @override
  State<ResolverEquipoScreen> createState() => _ResolverEquipoScreenState();
}

class _ResolverEquipoScreenState extends State<ResolverEquipoScreen> {
  late Future<({String equipoId, String miembroId})?> _futuro = _resolver();

  Future<({String equipoId, String miembroId})?> _resolver() {
    final uid = context.read<AutenticacionService>().usuarioActual!.uid;
    return context.read<UsuarioEquipoRepository>().buscar(uid);
  }

  void _reintentar() {
    setState(() => _futuro = _resolver());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<({String equipoId, String miembroId})?>(
      future: _futuro,
      builder: (context, snapshot) {
        // `hasError`, no solo `connectionState != done`: sin esto, si
        // `_resolver()` termina en una excepción (ej. agotó también el
        // último plazo de `get_con_respaldo`, red realmente rota) el
        // código caía al `resultado == null` de abajo y mandaba a
        // "Crear o unirse a un equipo" como si esta cuenta no
        // perteneciera a ninguno — mintiéndole a alguien que sí tiene
        // equipo pero cuya lectura falló.
        if (snapshot.connectionState != ConnectionState.done || snapshot.hasError) {
          return Scaffold(body: EsperaConAviso(onReintentar: _reintentar));
        }
        final resultado = snapshot.data;
        if (resultado == null) {
          return ElegirEquipoScreen(onListo: _reintentar);
        }
        return _ProveedoresDeEquipo(equipoId: resultado.equipoId);
      },
    );
  }
}

/// `StatefulWidget` y no `Stateless` a propósito: el `Future` de
/// `fetchById` se guarda una sola vez en `late _equipoFuturo` (mismo
/// truco que `_futuro` en `_ResolverEquipoScreenState` arriba — `late`
/// difiere la llamada a `context.read` hasta el primer `build`, ya con
/// el `State` montado). Antes se llamaba a `fetchById` directo adentro
/// de `build()`: cualquier rebuild de este widget (por ejemplo, si algo
/// más arriba en el árbol — Splash, tema, lo que sea — fuerza un
/// rebuild) creaba un `Future` nuevo en cada pasada, lo que reiniciaba
/// este `FutureBuilder` a `waiting` y reemplazaba a `PrincipalShellScreen`
/// (y todo lo que hubiera navegado adentro) por la pantalla de carga —
/// así parecía que la navegación "te sacaba" sola al medio de nada.
class _ProveedoresDeEquipo extends StatefulWidget {
  const _ProveedoresDeEquipo({required this.equipoId});

  final String equipoId;

  @override
  State<_ProveedoresDeEquipo> createState() => _ProveedoresDeEquipoState();
}

class _ProveedoresDeEquipoState extends State<_ProveedoresDeEquipo> {
  late Future<Equipo?> _equipoFuturo = _cargarEquipo();
  final _navigatorKey = GlobalKey<NavigatorState>();

  Future<Equipo?> _cargarEquipo() => context.read<EquipoRepository>().fetchById(widget.equipoId);

  void _reintentar() {
    setState(() => _equipoFuturo = _cargarEquipo());
  }

  @override
  Widget build(BuildContext context) {
    final equipoId = widget.equipoId;
    return FutureBuilder<Equipo?>(
      future: _equipoFuturo,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Scaffold(body: EsperaConAviso(onReintentar: _reintentar));
        }
        return MultiProvider(
          providers: [
            Provider<Equipo>.value(value: snapshot.data!),
            Provider<ConectividadService>(
              key: ValueKey(equipoId),
              create: (_) => ConectividadService(equipoId: equipoId),
            ),
            Provider<Repositorio<Ritmo>>(
              create: (_) => RitmoRepository(equipoId: equipoId),
            ),
            Provider<Repositorio<Artista>>(
              create: (_) => ArtistaRepository(equipoId: equipoId),
            ),
            Provider<CancionRepository>(
              create: (_) => CancionRepository(equipoId: equipoId),
            ),
            Provider<Repositorio<Cancion>>(
              create: (context) => context.read<CancionRepository>(),
            ),
            Provider<MiembroRepository>(
              create: (_) => MiembroRepository(equipoId: equipoId),
            ),
            Provider<Repositorio<Miembro>>(
              create: (context) => context.read<MiembroRepository>(),
            ),
            Provider<NotificacionesService>(
              create: (context) => NotificacionesService(context.read<MiembroRepository>()),
            ),
            Provider<Repositorio<PlantillaSetlist>>(
                create: (_) => FirestoreRepository(coleccionDeEquipo(equipoId, 'plantillasSetlist')
                    .withConverter<PlantillaSetlist>(
                        fromFirestore: PlantillaSetlist.converter.fromFirestore,
                        toFirestore: PlantillaSetlist.converter.toFirestore))),
            Provider<ActividadRepository>(
              create: (_) => ActividadRepository(equipoId: equipoId),
            ),
            Provider<Repositorio<Actividad>>(
              create: (context) => context.read<ActividadRepository>(),
            ),
            Provider<NotaRepository>(
              create: (_) => NotaRepository(equipoId: equipoId),
            ),
            Provider<Repositorio<Nota>>(
              create: (context) => context.read<NotaRepository>(),
            ),
            Provider<EjercicioRepository>(
              create: (_) => EjercicioRepository(equipoId: equipoId),
            ),
            Provider<Repositorio<Ejercicio>>(
              create: (context) => context.read<EjercicioRepository>(),
            ),
            Provider<FavoritaRepository>(
              create: (context) => FavoritaRepository(
                equipoId: equipoId,
                uid: context.read<AutenticacionService>().usuarioActual!.uid,
              ),
            ),
          ],
          // `Navigator` propio acá adentro, no `PrincipalShellScreen` como
          // child directo del `MultiProvider` — ver reporte del
          // 2026-11-28 (ProviderNotFoundException<Repositorio<Ritmo>> al
          // abrir "Agregar alabanza" o "Nueva actividad", reproducido en
          // vivo con el Flutter DevTools). El `Navigator` raíz de la app
          // (el que crea `MaterialApp`) vive POR ENCIMA de este
          // `MultiProvider`; cualquier pantalla que se empuja con
          // `Navigator.of(context).push(...)` desde adentro de
          // `PrincipalShellScreen` encuentra ese Navigator raíz (es el
          // único que había) y queda como hermana — no descendiente — de
          // este `MultiProvider` dentro del `Overlay`, así que no puede
          // leer ninguno de estos providers. Con un `Navigator` anidado
          // acá, `Navigator.of(context)` encuentra ESTE en cambio, y sus
          // rutas sí quedan debajo del `MultiProvider`.
          //
          // `NavigatorPopHandler` hace que el botón atrás del celular
          // primero intente cerrar una pantalla empujada en ESTE
          // Navigator anidado, y recién si no hay nada que cerrar lo deje
          // pasar al de arriba (volver a Acceso / salir de la app) — un
          // `Navigator` anidado sin esto no reacciona al botón físico.
          child: NavigatorPopHandler(
            onPopWithResult: (dynamic result) {
              _navigatorKey.currentState?.maybePop(result);
            },
            child: Navigator(
              key: _navigatorKey,
              onGenerateRoute: (_) => MaterialPageRoute(
                builder: (_) => const PrincipalShellScreen(),
              ),
            ),
          ),
        );
      },
    );
  }
}
