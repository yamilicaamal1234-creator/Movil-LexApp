import 'package:flutter/foundation.dart';

class ApiConstants {
  /// Dirección del backend, sin "/" al final.
  ///
  /// · Desarrollo: por defecto, la misma computadora (Chrome o emulador con
  ///   `adb reverse`).
  /// · Para instalar (Wi-Fi o datos móviles): la dirección pública con HTTPS de
  ///   config/produccion.json:
  ///   flutter build apk --release --dart-define-from-file=config/produccion.json
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://127.0.0.1:5000',
  );

  /// Una versión para instalar necesita una dirección pública real: con una IP
  /// local o sin HTTPS no funcionaría fuera de la computadora donde se creó.
  static bool get isReady => !kReleaseMode || isPublicUrl(baseUrl);

  @visibleForTesting
  static bool isPublicUrl(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.contains('.') &&
        !uri.host.toUpperCase().startsWith('CAMBIAR') &&
        (uri.path.isEmpty) &&
        !RegExp(r'^[0-9.]+$').hasMatch(uri.host);
  }
}
