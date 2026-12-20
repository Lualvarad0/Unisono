import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_nearby_connections_plus/flutter_nearby_connections_plus.dart';

import 'package:app_alabanzas/models/estado_en_vivo_local.dart';

export 'package:app_alabanzas/models/estado_en_vivo_local.dart';

/// Sincronización P2P de "Modo en vivo" entre celulares cercanos, sin
/// depender de internet — sale del prototipo aislado del Paso 4
/// (`prototipo_conexion_service.dart`), con dos diferencias para uso
/// real: acá el rol (líder/seguidor) lo decide `Miembro.roles` en vez de
/// elegirse a mano, y la conexión es automática — nadie tiene que tocar
/// "Conectar" en medio de un servicio.
class ConexionLocalService {
  ConexionLocalService() : _nearbyService = NearbyService();

  /// Debe matchear con `NSBonjourServices` en ios/Runner/Info.plist y
  /// tener 15 caracteres o menos (límite del paquete) — mismo valor que
  /// ya usaba el prototipo, ahí ya está configurado.
  static const _tipoDeServicio = 'app-alabanzas';

  final NearbyService _nearbyService;

  StreamSubscription? _estadoConexionSub;
  StreamSubscription? _mensajeSub;

  bool _iniciado = false;
  int _generacion = 0;
  final disponibles = ValueNotifier<bool>(false);
  final conectados = ValueNotifier<int>(0);
  EstadoEnVivoLocal? _emitido;

  /// Android e iOS entregan un sobre de canal nativo con la clave message.
  static EstadoEnVivoLocal decodificar(dynamic data) {
    final objeto = data is Map && data.containsKey('message') ? data['message'] : data;
    return EstadoEnVivoLocal.fromJson(
        Map<String, dynamic>.from((objeto is String ? jsonDecode(objeto) : objeto) as Map));
  }

  bool _esLider = false;
  List<Device> _dispositivos = const [];
  final _yaInvitados = <String>{};

  final _estadosController = StreamController<EstadoEnVivoLocal>.broadcast();
  final _ultimoEstadoPorActividad = <String, EstadoEnVivoLocal>{};

  /// Estados recibidos del líder, a medida que llegan.
  Stream<EstadoEnVivoLocal> get estados => _estadosController.stream;

  /// Último estado recibido para una actividad puntual — para no perderse
  /// el mensaje si la pantalla se abre después de que ya llegó.
  EstadoEnVivoLocal? ultimoEstado(String actividadId) => _ultimoEstadoPorActividad[actividadId];

  /// Arranca una sola vez por sesión (ver `PrincipalShellScreen`). Quien
  /// es líder anuncia este celular; el resto busca y se conecta solo al
  /// primero que encuentra, sin ninguna pantalla de "elige a quién
  /// conectarte" — a diferencia del prototipo, esto corre en segundo
  /// plano todo el tiempo que dure la sesión.
  Future<void> iniciar({required String nombreDispositivo, required bool esLider}) async {
    if (_iniciado) return;
    _iniciado = true;
    final generacion = ++_generacion;
    try {
      _esLider = esLider;

      final listo = Completer<void>();
      await _nearbyService.init(
        serviceType: _tipoDeServicio,
        strategy: Strategy.P2P_STAR,
        deviceName: nombreDispositivo,
        callback: (bool corriendo) {
          if (!listo.isCompleted && corriendo) listo.complete();
        },
      );
      await listo.future.timeout(const Duration(seconds: 8));

      if (generacion != _generacion) return;
      if (_esLider) {
        await _nearbyService.startAdvertisingPeer();
      } else {
        await _nearbyService.startBrowsingForPeers();
      }

      if (generacion != _generacion) return;
      _estadoConexionSub = _nearbyService.stateChangedSubscription(
        callback: (dispositivosEncontrados) {
          _dispositivos = dispositivosEncontrados;
          final previos = conectados.value;
          final activos = _dispositivos.where((d) => d.state == SessionState.connected).toList();
          conectados.value = activos.length;
          if (generacion != _generacion) return;
          if (_esLider) {
            if (activos.length > previos && _emitido != null) {
              unawaited(transmitir(_emitido!).catchError((Object error) {
                debugPrint('No se pudo reenviar la posición: $error');
              }));
            }
            return;
          }
          _yaInvitados.removeWhere((id) => !_dispositivos.any((d) => d.deviceId == id));
          for (final dispositivo in dispositivosEncontrados) {
            if (dispositivo.state == SessionState.notConnected &&
                _yaInvitados.add(dispositivo.deviceId)) {
              _nearbyService.invitePeer(
                deviceID: dispositivo.deviceId,
                deviceName: dispositivo.deviceName,
              );
            }
          }
        },
      );

      _mensajeSub = _nearbyService.dataReceivedSubscription(
        callback: (data) {
          if (_esLider) return;
          try {
            final estado = decodificar(data);
            if (!estado.esMasRecienteQue(ultimoEstado(estado.actividadId))) return;
            _ultimoEstadoPorActividad[estado.actividadId] = estado;
            _estadosController.add(estado);
          } catch (e) {
            // Payload malformado (no era JSON, o le faltaba `actividadId`):
            // se descarta sin tocar el estado vigente — ver doc de
            // `EstadoEnVivoLocal.fromJson`.
            if (kDebugMode) {
              debugPrint('ConexionLocalService: mensaje descartado ($e)');
            }
          }
        },
      );
      disponibles.value = true;
    } catch (e) {
      if (generacion != _generacion) return;
      _iniciado = false;
      disponibles.value = false;
      debugPrint('Nearby no disponible: $e');
    }
  }

  /// Sin efecto si este celular no es el líder — se llama junto con (no
  /// en vez de) el guardado en Firestore desde `EnVivoScreen` y
  /// `VistaEnVivoScreen`.
  Future<void> transmitir(EstadoEnVivoLocal estado) async {
    _emitido = estado;
    if (!_esLider) return;
    _ultimoEstadoPorActividad[estado.actividadId] = estado;
    final mensaje = jsonEncode(estado.toJson());
    final activos = _dispositivos.where((d) => d.state == SessionState.connected);
    final envios = await Future.wait(activos.map((d) async {
      try {
        await _nearbyService.sendMessage(d.deviceId, mensaje);
        return true;
      } catch (_) {
        return false;
      }
    }));
    if (envios.isNotEmpty && !envios.contains(true)) {
      throw StateError('No se pudo transmitir por Nearby');
    }
  }

  Future<void> detener() async {
    _generacion++;
    _emitido = null;
    _ultimoEstadoPorActividad.clear();
    _yaInvitados.clear();
    conectados.value = 0;
    disponibles.value = false;
    _dispositivos = const [];
    if (!_iniciado) return;
    _iniciado = false;
    _esLider = false;
    await _estadoConexionSub?.cancel();
    await _mensajeSub?.cancel();
    await _nearbyService.stopAdvertisingPeer();
    await _nearbyService.stopBrowsingForPeers();
  }
}
