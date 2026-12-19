import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../models/actividad.dart';
import '../../models/bloque_setlist.dart';
import '../../models/cancion.dart';
import '../../models/miembro.dart';
import '../../models/nota.dart';
import '../../models/ritmo.dart';
import '../../models/setlist_entry.dart';
import '../chordpro/chordpro_parser.dart';
import '../sync_local/conexion_local_service.dart';
import 'recorrido_en_vivo.dart';

const avisoVersion =
    'El líder usa una versión más nueva de Unísono. Actualiza la app para seguirlo.';
typedef PublicarEstado = Future<void> Function(EstadoEnVivoLocal evento);

/// Conserva una sola posición compartida por la entrada y el lector.
/// El transporte no bloquea la navegación del líder.
class SesionEnVivo extends ChangeNotifier {
  SesionEnVivo({required this.yo, required this.publicarNube, required this.publicarLocal});
  final Miembro yo;
  final PublicarEstado publicarNube, publicarLocal;
  final _estados = <String, EstadoEnVivoLocal>{};
  bool _cerrada = false;
  bool sinConexion = false;
  bool enLinea = false;
  int conectados = 0;
  bool localDisponible = false;
  List<Miembro> miembros = const [];
  List<Nota> notas = const [];
  List<Ritmo> ritmos = const [];
  void actualizarRitmos(List<Ritmo> lista) {
    ritmos = lista;
    notifyListeners();
  }

  Map<String, Cancion> canciones = const {};
  List<Actividad> _actividades = const [];
  Actividad? actividad;
  String? _fijada;
  List<PasoEnVivo> pasos = const [];
  List<SetlistEntry> entradas = const [];
  EstadoEnVivoLocal? get estado => _estados[actividad?.id];
  bool get activa => estado?.activa ?? false;
  bool get incompatible => estado?.incompatible ?? false;
  bool get esLider => yo.roles.contains(RolMiembro.lider);
  bool get dirige => esLider && (!activa || estado?.liderId == null || estado?.liderId == yo.id);
  bool get puedeAcordes => esLider || yo.roles.contains(RolMiembro.musico);
  String get usuario => yo.uid ?? yo.id;
  String get lider =>
      miembros.where((m) => m.id == estado?.liderId).firstOrNull?.nombre ??
      (dirige
          ? yo.nombre
          : miembros.where((m) => m.roles.contains(RolMiembro.lider)).firstOrNull?.nombre ??
              'el líder');
  String nombre(String id) => id == yo.id || id == yo.uid
      ? yo.nombre
      : miembros.where((m) => m.id == id || m.uid == id).firstOrNull?.nombre ?? 'Sin asignar';
  int get indice => estado == null ? 0 : indiceRecibido(pasos, estado!);
  PasoEnVivo? get actual => indice < 0 ? null : pasos.elementAtOrNull(indice);
  int get extra => estado?.vueltaExtra ?? 0;
  String get sesionId => estado?.sesionId ?? '';
  bool get completo => entradas.every((e) => canciones.containsKey(e.cancionId));
  void actualizarActividades(List<Actividad> lista) {
    _actividades = lista;
    for (final a in lista) {
      final recibido = a.estadoEnVivo;
      if (recibido != null) {
        _aceptar(recibido);
      } else if (a.enVivo || _estados[a.id]?.versionContrato == 1) {
        final previo = _estados[a.id];
        if (previo != null && previo.sesionId.isNotEmpty && previo.activa) continue;
        _aceptar(EstadoEnVivoLocal(
            actividadId: a.id,
            versionContrato: a.pasoActivoIndice == null ? 1 : 2,
            pasoActivoIndice: a.pasoActivoIndice,
            vueltaExtra: a.vueltaExtra,
            cancionActivaId: a.cancionActivaId,
            seccionActivaIndice: a.seccionActivaIndice,
            emitidoEn: DateTime.fromMillisecondsSinceEpoch(0)));
      }
    }
    _elegir();
  }

  void actualizarCanciones(List<Cancion> lista) {
    canciones = {for (final c in lista) c.id: c};
    _recalcular();
  }

  void actualizarEquipo(List<Miembro> lista) {
    miembros = lista;
    notifyListeners();
  }

  void actualizarNotas(List<Nota> lista) {
    notas = lista.where((n) => n.compartida).toList();
    notifyListeners();
  }

  void red({bool? internet, int? pares, bool? disponible}) {
    enLinea = internet ?? enLinea;
    conectados = pares ?? conectados;
    localDisponible = disponible ?? localDisponible;
    notifyListeners();
  }

  bool _aceptar(EstadoEnVivoLocal e) {
    if (!e.esMasRecienteQue(_estados[e.actividadId])) return false;
    _estados[e.actividadId] = e;
    return true;
  }

  void recibir(EstadoEnVivoLocal e) {
    if (_aceptar(e)) _elegir();
  }

  void fijar(bool entrar) {
    _fijada = entrar ? actividad?.id : null;
    if (!entrar) _elegir();
  }

  void _elegir() {
    final lista = [..._actividades]..sort((a, b) => a.fecha.compareTo(b.fecha));
    final hoy = DateTime.now();
    final anterior = actividad;
    actividad = lista.where((a) => a.id == _fijada).firstOrNull ??
        lista
            .where((a) => _estados[a.id]?.activa == true || _estados[a.id]?.incompatible == true)
            .firstOrNull ??
        lista.where((a) => !a.fecha.isBefore(hoy)).firstOrNull ??
        lista.lastOrNull;
    if (anterior?.id != actividad?.id ||
        !listEquals(anterior?.entradasOrdenadas, actividad?.entradasOrdenadas)) {
      _recalcular();
    } else {
      notifyListeners();
    }
  }

  void _recalcular() {
    final a = actividad;
    entradas = a?.entradasOrdenadas ?? const [];
    pasos = a == null
        ? const []
        : recorridoDe(
            a,
            {
              for (final id in entradas.map((e) => e.cancionId).toSet())
                if (canciones[id] != null)
                  id: ChordProParser.parse(canciones[id]!.contenidoChordPro)
            },
            datos: canciones);
    notifyListeners();
  }

  void iniciar() {
    if (!activa && completo && pasos.isNotEmpty) _enviar(0, nueva: true);
  }

  void ir(int i) {
    if (activa && i != indice && i >= 0 && i < pasos.length) _enviar(i);
  }

  void repetir() {
    if (activa && actual != null) _enviar(indice, vuelta: extra + 1);
  }

  void detener() {
    if (activa) _enviar(null);
  }

  void _enviar(int? i, {int vuelta = 0, bool nueva = false}) {
    if (!dirige || incompatible || actividad == null) return;
    final p = i == null ? null : pasos[i];
    final evento = EstadoEnVivoLocal(
        actividadId: actividad!.id,
        liderId: yo.id,
        sesionId: nueva || sesionId.isEmpty ? BloqueSetlist.nuevoId() : sesionId,
        secuencia: nueva ? 1 : (estado?.secuencia ?? 0) + 1,
        tipoEvento: p == null ? TipoEventoEnVivo.detener : TipoEventoEnVivo.cambio,
        pasoActivoIndice: i,
        vueltaExtra: vuelta,
        cancionActivaId: p?.cancionId,
        seccionActivaIndice: p?.seccionIndice ?? 0);
    _estados[evento.actividadId] = evento;
    sinConexion = false;
    notifyListeners();
    unawaited(_emitir(evento));
  }

  Future<void> _emitir(EstadoEnVivoLocal e) async {
    Future<bool> enviar(PublicarEstado salida) async {
      try {
        await salida(e).timeout(const Duration(seconds: 4));
        return true;
      } catch (_) {
        return false;
      }
    }

    // Firestore puede dejar la escritura pendiente al perder la red.
    // Enviar en paralelo permite que el equipo local siga inmediatamente.
    final pares = conectados;
    final resultados = await Future.wait([enviar(publicarNube), enviar(publicarLocal)]);
    if (_cerrada || estado != e) return;
    sinConexion = !resultados.first && (!resultados.last || pares == 0);
    notifyListeners();
  }

  @override
  void dispose() {
    _cerrada = true;
    super.dispose();
  }
}
