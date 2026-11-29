class ApiConstants {
  /// Dirección del backend. Por defecto la misma computadora (Chrome o emulador
  /// con `adb reverse`). En un teléfono físico se indica la IP de la PC en la red:
  ///   flutter run --dart-define=API_URL=http://192.168.1.50:5000
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://127.0.0.1:5000',
  );
}
