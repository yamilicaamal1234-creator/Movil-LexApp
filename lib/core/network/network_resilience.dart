import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../constants/api_constants.dart';

/// Tiempos de espera para internet móvil. El plan gratuito de Render tarda cerca
/// de un minuto en encender el backend: la conexión se abre rápido, pero la
/// respuesta tarda. En el navegador, el tiempo de conexión incluye esa espera.
const networkConnectTimeout = Duration(seconds: kIsWeb ? 90 : 30);
const networkReceiveTimeout = Duration(seconds: 90);

/// Repite las consultas (GET) cuando la señal se corta o el servidor se está
/// iniciando. Nunca repite pagos, mensajes ni otros envíos: podrían duplicarse.
class RetryInterceptor extends Interceptor {
  RetryInterceptor(
    this._dio, {
    this.delays = const [Duration(seconds: 1), Duration(seconds: 3)],
  });

  final Dio _dio;
  final List<Duration> delays;

  static const _attemptKey = 'retryAttempt';

  static bool isTemporary(DioException error) =>
      error.type == DioExceptionType.connectionError ||
      const [502, 503, 504].contains(error.response?.statusCode);

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final attempt = options.extra[_attemptKey] as int? ?? 0;
    if (options.method.toUpperCase() != 'GET' ||
        attempt >= delays.length ||
        !isTemporary(err)) {
      return handler.next(err);
    }
    await Future<void>.delayed(delays[attempt]);
    options.extra[_attemptKey] = attempt + 1;
    try {
      handler.resolve(await _dio.fetch<dynamic>(options));
    } on DioException catch (error) {
      handler.next(error);
    }
  }
}

/// Despierta el backend al abrir la app, mientras el usuario inicia sesión.
Future<void> wakeUpServer() async {
  final dio = Dio(
    BaseOptions(
      baseUrl: ApiConstants.baseUrl,
      connectTimeout: networkConnectTimeout,
      receiveTimeout: networkReceiveTimeout,
    ),
  );
  try {
    await dio.get<dynamic>('/api/salud');
  } catch (_) {
    // Sin señal: cada pantalla muestra su propio aviso.
  } finally {
    dio.close();
  }
}
