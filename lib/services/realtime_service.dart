import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:signalr_netcore/signalr_client.dart';

import '../core/network/api_client.dart';
import '../core/network/api_config.dart';
import '../models/backend_models.dart';

/// Aviso de "escribiendo…" del otro participante de un caso.
class TypingEvent {
  const TypingEvent(this.caseId, this.name);
  final int caseId;
  final String name;
}

/// Conexión en tiempo real con el backend (SignalR, `/api/hubs/lexapp`), la misma
/// que usa la web del abogado. Eventos:
///   · MensajeNuevo      → [messages]
///   · MensajesLeidos    → [readReceipts] (id del caso)
///   · Escribiendo       → [typing]
///   · NotificacionNueva → [notifications]
/// Los mensajes se siguen enviando por la API REST; el hub solo avisa para no tener
/// que recargar. Si se cae la conexión (cambio de Wi-Fi a datos, sin señal, app en
/// segundo plano), se reintenta sola y [connected] avisa para volver a consultar:
/// lo que llegó mientras no había conexión no se recibe después.
class RealtimeService {
  RealtimeService(this._api);

  /// Espera entre intentos: 5, 10, 20 y después siempre 30 segundos.
  static const _retrySeconds = [5, 10, 20, 30];

  final ApiClient _api;
  HubConnection? _hub;
  Timer? _retry;
  bool _wanted = false;
  int _failures = 0;
  AppLifecycleListener? _lifecycle;

  final _messages = StreamController<BackendMessage>.broadcast();
  final _readReceipts = StreamController<int>.broadcast();
  final _typing = StreamController<TypingEvent>.broadcast();
  final _notifications = StreamController<void>.broadcast();
  final _connected = StreamController<void>.broadcast();

  Stream<BackendMessage> get messages => _messages.stream;
  Stream<int> get readReceipts => _readReceipts.stream;
  Stream<TypingEvent> get typing => _typing.stream;
  Stream<void> get notifications => _notifications.stream;

  /// Se conectó o se volvió a conectar: hay que volver a consultar los datos.
  Stream<void> get connected => _connected.stream;

  bool get isConnected => _hub?.state == HubConnectionState.Connected;

  /// Conecta si hay sesión. Se puede llamar varias veces (no duplica la conexión).
  Future<void> connect() async {
    _wanted = true;
    _lifecycle ??= AppLifecycleListener(onResume: _onResume);
    final token = await _api.getToken();
    if (token == null || token.isEmpty) return;

    final hub = _hub ??= _build();
    if (hub.state != HubConnectionState.Disconnected) return;
    try {
      await hub.start();
      _failures = 0;
      _connected.add(null);
    } catch (_) {
      _scheduleRetry();
    }
  }

  /// Al cerrar sesión: corta la conexión y deja de reintentar.
  Future<void> disconnect() async {
    _wanted = false;
    _failures = 0;
    _lifecycle?.dispose();
    _lifecycle = null;
    _retry?.cancel();
    _retry = null;
    final hub = _hub;
    _hub = null;
    if (hub != null) {
      try {
        await hub.stop();
      } catch (_) {}
    }
  }

  /// Avisa al otro participante del caso que estoy escribiendo.
  Future<void> sendTyping(int caseId) async {
    final hub = _hub;
    if (hub == null || hub.state != HubConnectionState.Connected) return;
    try {
      await hub.invoke('Escribiendo', args: <Object>[caseId]);
    } catch (_) {}
  }

  HubConnection _build() {
    final hub = HubConnectionBuilder()
        .withUrl(
          '${ApiConfig.baseUrl}/api/hubs/lexapp',
          options: HttpConnectionOptions(
            // Se lee en cada (re)conexión, así usa siempre el token vigente.
            accessTokenFactory: () async => (await _api.getToken()) ?? '',
          ),
        )
        .withAutomaticReconnect()
        .build();

    hub.on('MensajeNuevo', (args) {
      final data = args?.firstOrNull;
      if (data is Map) {
        try {
          _messages.add(
            BackendMessage.fromJson(Map<String, dynamic>.from(data)),
          );
        } catch (_) {}
      }
    });
    hub.on('MensajesLeidos', (args) {
      final data = args?.firstOrNull;
      if (data is Map) {
        final caseId = int.tryParse('${data['idCaso'] ?? data['IdCaso']}');
        if (caseId != null) _readReceipts.add(caseId);
      }
    });
    hub.on('Escribiendo', (args) {
      final data = args?.firstOrNull;
      if (data is Map) {
        final caseId = int.tryParse('${data['idCaso'] ?? data['IdCaso']}');
        final name = '${data['nombre'] ?? data['Nombre'] ?? ''}';
        if (caseId != null) _typing.add(TypingEvent(caseId, name));
      }
    });
    hub.on('NotificacionNueva', (_) => _notifications.add(null));
    hub.onreconnected(({connectionId}) {
      _failures = 0;
      _connected.add(null);
    });
    hub.onclose(({error}) => _scheduleRetry());
    return hub;
  }

  /// Al volver a la app no se espera el siguiente intento: el teléfono suele
  /// cortar la conexión en segundo plano.
  void _onResume() {
    if (!_wanted) return;
    _retry?.cancel();
    _retry = null;
    _failures = 0;
    if (isConnected) {
      _connected.add(null);
    } else {
      unawaited(connect());
    }
  }

  void _scheduleRetry() {
    if (!_wanted || _retry != null) return;
    final step = _failures.clamp(0, _retrySeconds.length - 1);
    _failures++;
    _retry = Timer(Duration(seconds: _retrySeconds[step]), () {
      _retry = null;
      if (_wanted) connect();
    });
  }
}
