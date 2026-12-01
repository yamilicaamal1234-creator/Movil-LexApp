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

  /// Envía un archivo (PDF, JPG o PNG, máx. 10 MB) al chat del caso, con texto opcional.
  Future<BackendMessage> sendAttachment(
    int caseId, {
    required List<int> bytes,
    required String fileName,
    String? text,
  }) async {
    final formData = FormData.fromMap({
      'archivo': MultipartFile.fromBytes(bytes, filename: fileName),
      if (text != null && text.trim().isNotEmpty) 'mensajeTexto': text.trim(),
    });
    final response = await api.dio.post(
      '/api/casos/$caseId/mensajes/adjunto',
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
    return BackendMessage.fromJson(_map(response.data));
  }

  /// Enlaces temporales (10 min) para ver o descargar el adjunto de un mensaje.
  Future<({String url, String urlDescarga})> getAttachmentUrl(
    int caseId,
    int messageId,
  ) async {
    final response = await api.dio.get(
      '/api/casos/$caseId/mensajes/$messageId/adjunto',
    );
    final data = _map(response.data);
    final url = (data['url'] ?? data['Url'])?.toString() ?? '';
    return (
      url: url,
      urlDescarga: (data['urlDescarga'] ?? data['UrlDescarga'])?.toString() ?? url,
    );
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

  /// Enlaces temporales (10 min) para ver o descargar un documento del caso.
  /// Los archivos están en un bucket privado: sin este enlace no se pueden abrir.
  Future<({String url, String urlDescarga})> getDocumentUrl(
    int caseId,
    int documentId,
  ) async {
    final response = await api.dio.get(
      '/api/casos/$caseId/documentos/$documentId/url',
    );
    final data = _map(response.data);
    final url = (data['url'] ?? data['Url'])?.toString() ?? '';
    final download =
        (data['urlDescarga'] ?? data['UrlDescarga'])?.toString() ?? url;
    return (url: url, urlDescarga: download);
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

  /// [invoiceId] liga el pago a un cobro (factura) concreto; el backend la
  /// marca como pagada. Sin él, el backend busca un cobro con el mismo monto.
  Future<BackendPayment> processPayment({
    required int caseId,
    required double amount,
    required String paymentMethod,
    int? invoiceId,
  }) async {
    final response = await api.dio.post(
      '/api/Pagos/procesar',
      data: {
        'IdCaso': caseId,
        'Monto': amount,
        'MetodoPago': paymentMethod,
        if (invoiceId != null) 'IdFactura': invoiceId,
      },
    );
    return BackendPayment.fromJson(_map(response.data));
  }

  /// Sala de videollamada (Jitsi) de la cita: la misma que usa el abogado en la web.
  /// Si la cita no tenía enlace, el backend lo genera.
  Future<String> getMeetingRoom(int caseId, int appointmentId) async {
    final response = await api.dio.post(
      '/api/casos/$caseId/citas/$appointmentId/sala',
    );
    final data = _map(response.data);
    return (data['sala'] ?? data['Sala'])?.toString() ?? '';
  }

  /// Cancela una cita del caso. El backend avisa al abogado y lo deja en el historial.
  Future<void> cancelAppointment(int caseId, int appointmentId) async {
    await api.dio.patch(
      '/api/casos/$caseId/citas/$appointmentId/estado',
      data: {'estadoCita': 'cancelada'},
    );
  }

  /// Cobros (facturas) que el abogado emitió para el caso.
  Future<List<BackendInvoice>> getInvoices(int caseId) async {
    final response = await api.dio.get('/api/casos/$caseId/facturas');
    return _list(
      response.data,
    ).map((item) => BackendInvoice.fromJson(_map(item))).toList();
  }

  /// Lo que falta por pagar de los honorarios del caso (MXN); null si el caso
  /// no tiene un costo pactado.
  Future<double?> getFeeBalance(int caseId) async {
    final response = await api.dio.get('/api/expedientes/$caseId/finanzas');
    final cents = _map(response.data)['saldoHonorariosCentavos'];
    return cents is num ? cents / 100 : null;
  }

  /// Cobros por pagar (pendientes o vencidos) de todos los casos activos.
  Future<List<BackendInvoice>> getPendingInvoices() async {
    final cases = await getCases();
    final active = cases.where(
      (item) => item.estadoCaso != 'cerrado' && item.estadoCaso != 'cancelado',
    );
    final perCase = await Future.wait(
      active.map((item) => getInvoices(item.idCaso)),
    );
    final pending = perCase.expand((list) => list).where((f) => f.porPagar);
    return pending.toList()
      ..sort((a, b) => a.fechaEmision.compareTo(b.fechaEmision));
  }

  Future<List<BackendNotification>> getNotifications() async {
    final response = await api.dio.get('/api/notificaciones');
    return _list(
      response.data,
    ).map((item) => BackendNotification.fromJson(_map(item))).toList();
  }

  Future<void> markNotificationRead(int notificationId) async {
    await api.dio.patch('/api/notificaciones/$notificationId/leer');
  }

  Future<void> markAllNotificationsRead() async {
    await api.dio.patch('/api/notificaciones/leer-todas');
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
        // Opcional: vacío se manda como null.
        'Comentario': comment.trim().isEmpty ? null : comment.trim(),
      },
    );
    return BackendReview.fromJson(_map(response.data));
  }

  /// Sube un documento al caso. Lo que sube el cliente queda "pendiente de revisión"
  /// hasta que el abogado lo revisa. Usa los bytes del archivo para que funcione
  /// también en la versión web (Chrome), donde no hay ruta de archivo.
  Future<BackendDocument> uploadDocument({
    required int caseId,
    required List<int> bytes,
    required String fileName,
    String? tipoDocumento,
  }) async {
    final formData = FormData.fromMap({
      'archivo': MultipartFile.fromBytes(bytes, filename: fileName),
      if (tipoDocumento != null) 'tipoDocumento': tipoDocumento,
    });
    final response = await api.dio.post(
      '/api/casos/$caseId/documentos',
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
    return BackendDocument.fromJson(_map(response.data));
  }

  /// Revoca el token en el backend y luego borra la sesión local.
  /// Si no hay red o el token ya no es válido, igual se cierra la sesión.
  Future<void> logout() async {
    try {
      await api.dio.post('/api/auth/cerrar-sesion');
    } catch (_) {
      // Sin conexión o token vencido: no impide salir.
    } finally {
      await api.clearSession();
    }
  }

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
