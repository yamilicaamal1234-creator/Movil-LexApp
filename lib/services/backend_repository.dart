import 'package:dio/dio.dart';
import '../core/network/api_client.dart';
import '../models/backend_models.dart';

class BackendRepository {
  BackendRepository(this.api);
  final ApiClient api;

  Future<BackendUser?> login({
    required String email,
    required String password,
  }) async {
    final response = await api.dio.post(
      '/api/auth/login',
      data: {'Email': email, 'Password': password},
    );
    final data = _map(response.data);
    final token = data['token']?.toString() ?? data['Token']?.toString();
    if (token == null || token.isEmpty) {
      throw const FormatException(
        'La respuesta de inicio de sesión no incluye Token.',
      );
    }
    await api.saveToken(token);
    return BackendUser.fromJson(data);
  }

  Future<List<BackendCase>> getCases() async {
    final response = await api.dio.get('/api/casos/mis-casos');
    return _list(
      response.data,
    ).map((item) => BackendCase.fromJson(_map(item))).toList();
  }

  Future<BackendCaseDetail> getCaseDetail(int caseId) async {
    final response = await api.dio.get('/api/casos/$caseId');
    return BackendCaseDetail.fromJson(_map(response.data));
  }

  Future<BackendDashboard> getDashboard({
    int page = 1,
    int pageSize = 50,
    String? state,
  }) async {
    final response = await api.dio.get(
      '/api/expedientes/dashboard',
      queryParameters: {
        'Pagina': page,
        'TamanoPagina': pageSize,
        if (state != null) 'Estado': state,
      },
    );
    return BackendDashboard.fromJson(_map(response.data));
  }

  Future<List<BackendDashboardCase>> getAllDashboardCases() async {
    final firstPage = await getDashboard();
    if (firstPage.totalPaginas <= 1) return firstPage.expedientes;

    final cases = [...firstPage.expedientes];
    for (
      var pageNumber = 2;
      pageNumber <= firstPage.totalPaginas;
      pageNumber++
    ) {
      final page = await getDashboard(page: pageNumber);
      cases.addAll(page.expedientes);
    }
    return cases;
  }

  Future<BackendTimeline> getTimeline(int caseId) async {
    final response = await api.dio.get('/api/expedientes/$caseId/timeline');
    return BackendTimeline.fromJson(_map(response.data));
  }

  Future<List<BackendMessage>> getMessages(int caseId) async {
    final response = await api.dio.get('/api/casos/$caseId/mensajes');
    return _list(
      response.data,
    ).map((item) => BackendMessage.fromJson(_map(item))).toList();
  }

  Future<BackendMessage?> sendMessage(int caseId, String text) async {
    final response = await api.dio.post(
      '/api/casos/$caseId/mensajes',
      data: {'MensajeTexto': text},
    );
    return BackendMessage.fromJson(_map(response.data));
  }

  Future<BackendUnreadMessages> getUnreadMessages(int caseId) async {
    final response = await api.dio.get('/api/casos/$caseId/mensajes/no-leidos');
    return BackendUnreadMessages.fromJson(_map(response.data));
  }

  Future<int> markMessagesRead(int caseId) async {
    final response = await api.dio.patch(
      '/api/casos/$caseId/mensajes/marcar-leidos',
    );
    return _int(_value(_map(response.data), 'mensajesMarcados'));
  }

  Future<List<BackendDocument>> getDocuments(int caseId) async {
    final response = await api.dio.get('/api/casos/$caseId/documentos');
    return _list(
      response.data,
    ).map((item) => BackendDocument.fromJson(_map(item))).toList();
  }

  Future<BackendContract> getContract(int caseId) async {
    final response = await api.dio.get('/api/Contratos/caso/$caseId');
    return BackendContract.fromJson(_map(response.data));
  }

  Future<BackendContract> signContract({
    required int caseId,
    required String signatureHash,
  }) async {
    final response = await api.dio.post(
      '/api/Contratos/firmar',
      data: {'IdCaso': caseId, 'FirmaHash': signatureHash},
    );
    return BackendContract.fromJson(_map(response.data));
  }

  Future<BackendPayment> processPayment({
    required int caseId,
    required double amount,
    required String paymentMethod,
  }) async {
    final response = await api.dio.post(
      '/api/Pagos/procesar',
      data: {'IdCaso': caseId, 'Monto': amount, 'MetodoPago': paymentMethod},
    );
    return BackendPayment.fromJson(_map(response.data));
  }

  Future<List<BackendPayment>> getPaymentHistory() async {
    final response = await api.dio.get('/api/Pagos/historial');
    return _list(
      response.data,
    ).map((item) => BackendPayment.fromJson(_map(item))).toList();
  }

  Future<BackendAppointment> scheduleAppointment({
    required int caseId,
    required int lawyerId,
    required DateTime dateTime,
    required String modality,
  }) async {
    final response = await api.dio.post(
      '/api/Citas/agendar',
      data: {
        'IdCaso': caseId,
        'IdAbogado': lawyerId,
        'FechaHora': dateTime.toUtc().toIso8601String(),
        'Modalidad': modality,
      },
    );
    return BackendAppointment.fromJson(_map(response.data));
  }

  Future<List<BackendAppointment>> getAppointments() async {
    final response = await api.dio.get('/api/Citas/mis-citas');
    return _list(
      response.data,
    ).map((item) => BackendAppointment.fromJson(_map(item))).toList();
  }

  Future<BackendReview> finalizeCase({
    required int caseId,
    required int lawyerId,
    required int rating,
    required String comment,
  }) async {
    final response = await api.dio.post(
      '/api/Resenas/finalizar-caso',
      data: {
        'IdCaso': caseId,
        'IdAbogado': lawyerId,
        'Calificacion': rating,
        'Comentario': comment,
      },
    );
    return BackendReview.fromJson(_map(response.data));
  }

  Future<BackendDocument> uploadDocument({
    required int caseId,
    required String filePath,
    required String fileName,
    String? tipoDocumento,
  }) async {
    final formData = FormData.fromMap({
      'archivo': await MultipartFile.fromFile(filePath, filename: fileName),
      if (tipoDocumento != null) 'tipo_documento': tipoDocumento,
    });
    final response = await api.dio.post(
      '/api/casos/$caseId/documentos',
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
    return BackendDocument.fromJson(_map(response.data));
  }

  Future<void> logout() => api.clearSession();

  static Map<String, dynamic> _map(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is List && value.isNotEmpty && value.first is Map) {
      return Map<String, dynamic>.from(value.first as Map);
    }
    return {};
  }

  static List<dynamic> _list(dynamic value) {
    if (value is List) return value;
    if (value is Map) {
      final candidates = ['data', 'items', 'results', 'expedientes'];
      for (final key in candidates) {
        final nested =
            value[key] ?? value[key[0].toUpperCase() + key.substring(1)];
        if (nested is List) return nested;
      }
    }
    return const [];
  }

  static dynamic _value(Map<String, dynamic> json, String property) =>
      json[property] ??
      json['${property[0].toUpperCase()}${property.substring(1)}'];

  static int _int(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
