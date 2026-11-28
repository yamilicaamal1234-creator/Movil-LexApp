class BackendUser {
  final int idUsuario;
  final String email;
  final String tipoUsuario;
  final int idPerfil;
  final String? estadoVerificacion;

  const BackendUser({
    required this.idUsuario,
    required this.email,
    required this.tipoUsuario,
    required this.idPerfil,
    this.estadoVerificacion,
  });

  factory BackendUser.fromJson(Map<String, dynamic> json) => BackendUser(
    idUsuario: _int(_value(json, 'idUsuario')),
    email: _string(_value(json, 'email')),
    tipoUsuario: _string(_value(json, 'tipoUsuario')),
    idPerfil: _int(_value(json, 'idPerfil')),
    estadoVerificacion: _nullableString(_value(json, 'estadoVerificacion')),
  );
}

class BackendClient {
  final int idCliente;
  final int idUsuario;
  final String primerNombre;
  final String? segundoNombre;
  final String apellidoPaterno;
  final String apellidoMaterno;
  final String? telefono;
  final String? direccionResidencia;

  const BackendClient({
    required this.idCliente,
    required this.idUsuario,
    required this.primerNombre,
    this.segundoNombre,
    required this.apellidoPaterno,
    required this.apellidoMaterno,
    this.telefono,
    this.direccionResidencia,
  });

  String get fullName => [
    primerNombre,
    segundoNombre,
    apellidoPaterno,
    apellidoMaterno,
  ].whereType<String>().where((value) => value.trim().isNotEmpty).join(' ');

  factory BackendClient.fromJson(Map<String, dynamic> json) => BackendClient(
    idCliente: _int(json['id_cliente']),
    idUsuario: _int(json['id_usuario']),
    primerNombre: _string(json['primer_nombre']),
    segundoNombre: _nullableString(json['segundo_nombre']),
    apellidoPaterno: _string(json['apellido_paterno']),
    apellidoMaterno: _string(json['apellido_materno']),
    telefono: _nullableString(json['telefono']),
    direccionResidencia: _nullableString(json['direccion_residencia']),
  );
}

class BackendCase {
  final int idCaso;
  final int idCliente;
  final String nombreCliente;
  final int idAbogado;
  final String nombreAbogado;
  final String titulo;
  final String estadoCaso;
  final int? costoTotalCentavos;
  final int? progresoPorcentaje;
  final DateTime fechaCreacion;

  const BackendCase({
    required this.idCaso,
    required this.idCliente,
    required this.nombreCliente,
    required this.idAbogado,
    required this.nombreAbogado,
    required this.titulo,
    required this.estadoCaso,
    this.costoTotalCentavos,
    this.progresoPorcentaje,
    required this.fechaCreacion,
  });

  factory BackendCase.fromJson(Map<String, dynamic> json) => BackendCase(
    idCaso: _int(_value(json, 'idCaso')),
    idCliente: _int(_value(json, 'idCliente')),
    nombreCliente: _string(_value(json, 'nombreCliente')),
    idAbogado: _int(_value(json, 'idAbogado')),
    nombreAbogado: _string(_value(json, 'nombreAbogado')),
    titulo: _string(_value(json, 'titulo')),
    estadoCaso: _string(_value(json, 'estadoCaso')),
    costoTotalCentavos: _value(json, 'costoTotalCentavos') == null
        ? null
        : _int(_value(json, 'costoTotalCentavos')),
    progresoPorcentaje: _value(json, 'progresoPorcentaje') == null
        ? null
        : _int(_value(json, 'progresoPorcentaje')),
    fechaCreacion: _date(_value(json, 'fechaCreacion')),
  );

  double? get costoTotalPesos =>
      costoTotalCentavos == null ? null : costoTotalCentavos! / 100;
}

class BackendCaseDetail {
  final int idCaso;
  final int idCliente;
  final String nombreCliente;
  final String? emailCliente;
  final String? telefonoCliente;
  final int idAbogado;
  final String nombreAbogado;
  final String? emailAbogado;
  final String? telefonoAbogado;
  final String titulo;
  final String? descripcion;
  final String estadoCaso;
  final int? costoTotalCentavos;
  final int? progresoPorcentaje;
  final DateTime fechaCreacion;
  final DateTime updatedAt;
  final int totalDocumentos;
  final int totalMensajes;
  final int totalCitas;
  final int totalFacturas;

  const BackendCaseDetail({
    required this.idCaso,
    required this.idCliente,
    required this.nombreCliente,
    this.emailCliente,
    this.telefonoCliente,
    required this.idAbogado,
    required this.nombreAbogado,
    this.emailAbogado,
    this.telefonoAbogado,
    required this.titulo,
    this.descripcion,
    required this.estadoCaso,
    this.costoTotalCentavos,
    this.progresoPorcentaje,
    required this.fechaCreacion,
    required this.updatedAt,
    required this.totalDocumentos,
    required this.totalMensajes,
    required this.totalCitas,
    required this.totalFacturas,
  });

  factory BackendCaseDetail.fromJson(Map<String, dynamic> json) =>
      BackendCaseDetail(
        idCaso: _int(_value(json, 'idCaso')),
        idCliente: _int(_value(json, 'idCliente')),
        nombreCliente: _string(_value(json, 'nombreCliente')),
        emailCliente: _nullableString(_value(json, 'emailCliente')),
        telefonoCliente: _nullableString(_value(json, 'telefonoCliente')),
        idAbogado: _int(_value(json, 'idAbogado')),
        nombreAbogado: _string(_value(json, 'nombreAbogado')),
        emailAbogado: _nullableString(_value(json, 'emailAbogado')),
        telefonoAbogado: _nullableString(_value(json, 'telefonoAbogado')),
        titulo: _string(_value(json, 'titulo')),
        descripcion: _nullableString(_value(json, 'descripcion')),
        estadoCaso: _string(_value(json, 'estadoCaso')),
        costoTotalCentavos: _optionalInt(_value(json, 'costoTotalCentavos')),
        progresoPorcentaje: _optionalInt(_value(json, 'progresoPorcentaje')),
        fechaCreacion: _date(_value(json, 'fechaCreacion')),
        updatedAt: _date(_value(json, 'updatedAt')),
        totalDocumentos: _int(_value(json, 'totalDocumentos')),
        totalMensajes: _int(_value(json, 'totalMensajes')),
        totalCitas: _int(_value(json, 'totalCitas')),
        totalFacturas: _int(_value(json, 'totalFacturas')),
      );

  double? get costoTotalPesos =>
      costoTotalCentavos == null ? null : costoTotalCentavos! / 100;
}

class BackendDashboard {
  final int total;
  final int pagina;
  final int tamanoPagina;
  final int totalPaginas;
  final List<BackendDashboardCase> expedientes;
  final int totalAbiertos;
  final int totalEnProgreso;
  final int totalCerrados;
  final int totalCancelados;

  const BackendDashboard({
    required this.total,
    required this.pagina,
    required this.tamanoPagina,
    required this.totalPaginas,
    required this.expedientes,
    required this.totalAbiertos,
    required this.totalEnProgreso,
    required this.totalCerrados,
    required this.totalCancelados,
  });

  factory BackendDashboard.fromJson(Map<String, dynamic> json) =>
      BackendDashboard(
        total: _int(_value(json, 'total')),
        pagina: _int(_value(json, 'pagina')),
        tamanoPagina: _int(_value(json, 'tamanoPagina')),
        totalPaginas: _int(_value(json, 'totalPaginas')),
        expedientes: _objects(
          _value(json, 'expedientes'),
        ).map(BackendDashboardCase.fromJson).toList(),
        totalAbiertos: _int(_value(json, 'totalAbiertos')),
        totalEnProgreso: _int(_value(json, 'totalEnProgreso')),
        totalCerrados: _int(_value(json, 'totalCerrados')),
        totalCancelados: _int(_value(json, 'totalCancelados')),
      );
}

class BackendDashboardCase {
  final int idCaso;
  final String titulo;
  final String estadoCaso;
  final int progresoPorcentaje;
  final String nombreContraparte;
  final DateTime fechaCreacion;
  final DateTime ultimaActualizacion;
  final int mensajesNoLeidos;
  final int totalDocumentos;
  final int totalCitas;
  final int costoTotalCentavos;
  final int facturasPendientesCentavos;
  final BackendNextAppointment? proximaCita;

  const BackendDashboardCase({
    required this.idCaso,
    required this.titulo,
    required this.estadoCaso,
    required this.progresoPorcentaje,
    required this.nombreContraparte,
    required this.fechaCreacion,
    required this.ultimaActualizacion,
    required this.mensajesNoLeidos,
    required this.totalDocumentos,
    required this.totalCitas,
    required this.costoTotalCentavos,
    required this.facturasPendientesCentavos,
    this.proximaCita,
  });

  factory BackendDashboardCase.fromJson(Map<String, dynamic> json) =>
      BackendDashboardCase(
        idCaso: _int(_value(json, 'idCaso')),
        titulo: _string(_value(json, 'titulo')),
        estadoCaso: _string(_value(json, 'estadoCaso')),
        progresoPorcentaje: _int(_value(json, 'progresoPorcentaje')),
        nombreContraparte: _string(_value(json, 'nombreContraparte')),
        fechaCreacion: _date(_value(json, 'fechaCreacion')),
        ultimaActualizacion: _date(_value(json, 'ultimaActualizacion')),
        mensajesNoLeidos: _int(_value(json, 'mensajesNoLeidos')),
        totalDocumentos: _int(_value(json, 'totalDocumentos')),
        totalCitas: _int(_value(json, 'totalCitas')),
        costoTotalCentavos: _int(_value(json, 'costoTotalCentavos')),
        facturasPendientesCentavos: _int(
          _value(json, 'facturasPendientesCentavos'),
        ),
        proximaCita: _value(json, 'proximaCita') is Map
            ? BackendNextAppointment.fromJson(
                Map<String, dynamic>.from(_value(json, 'proximaCita') as Map),
              )
            : null,
      );

  double get costoTotalPesos => costoTotalCentavos / 100;
  double get facturasPendientesPesos => facturasPendientesCentavos / 100;
}

class BackendNextAppointment {
  final int idCita;
  final DateTime fechaHoraInicio;
  final String? modalidad;
  final String estadoCita;

  const BackendNextAppointment({
    required this.idCita,
    required this.fechaHoraInicio,
    this.modalidad,
    required this.estadoCita,
  });

  factory BackendNextAppointment.fromJson(Map<String, dynamic> json) =>
      BackendNextAppointment(
        idCita: _int(_value(json, 'idCita')),
        fechaHoraInicio: _date(_value(json, 'fechaHoraInicio')),
        modalidad: _nullableString(_value(json, 'modalidad')),
        estadoCita: _string(_value(json, 'estadoCita')),
      );
}

class BackendTimeline {
  final int idCaso;
  final String tituloCaso;
  final List<BackendTimelineEvent> eventos;

  const BackendTimeline({
    required this.idCaso,
    required this.tituloCaso,
    required this.eventos,
  });

  factory BackendTimeline.fromJson(Map<String, dynamic> json) =>
      BackendTimeline(
        idCaso: _int(_value(json, 'idCaso')),
        tituloCaso: _string(_value(json, 'tituloCaso')),
        eventos: _objects(
          _value(json, 'eventos'),
        ).map(BackendTimelineEvent.fromJson).toList(),
      );
}

class BackendTimelineEvent {
  final String tipoEvento;
  final int idEvento;
  final DateTime fechaHora;
  final String descripcion;
  final dynamic metadata;

  const BackendTimelineEvent({
    required this.tipoEvento,
    required this.idEvento,
    required this.fechaHora,
    required this.descripcion,
    this.metadata,
  });

  factory BackendTimelineEvent.fromJson(Map<String, dynamic> json) =>
      BackendTimelineEvent(
        tipoEvento: _string(_value(json, 'tipoEvento')),
        idEvento: _int(_value(json, 'idEvento')),
        fechaHora: _date(_value(json, 'fechaHora')),
        descripcion: _string(_value(json, 'descripcion')),
        metadata: _value(json, 'metadata'),
      );
}

class BackendMessage {
  final int idMensaje;
  final int idCaso;
  final int idRemitente;
  final String nombreRemitente;
  final String mensajeTexto;
  final DateTime fechaHora;
  final bool leido;
  final String? tipoMensaje;
  final String? archivoUrl;
  final String? archivoNombre;

  const BackendMessage({
    required this.idMensaje,
    required this.idCaso,
    required this.idRemitente,
    required this.nombreRemitente,
    required this.mensajeTexto,
    required this.fechaHora,
    required this.leido,
    this.tipoMensaje,
    this.archivoUrl,
    this.archivoNombre,
  });

  factory BackendMessage.fromJson(Map<String, dynamic> json) => BackendMessage(
    idMensaje: _int(_value(json, 'idMensaje')),
    idCaso: _int(_value(json, 'idCaso')),
    idRemitente: _int(_value(json, 'idRemitente')),
    nombreRemitente: _string(_value(json, 'nombreRemitente')),
    mensajeTexto: _string(_value(json, 'mensajeTexto')),
    fechaHora: _date(_value(json, 'fechaHora')).toLocal(),
    leido: _value(json, 'leido') == true,
    tipoMensaje: _nullableString(_value(json, 'tipoMensaje')),
    archivoUrl: _nullableString(_value(json, 'archivoUrl')),
    archivoNombre: _nullableString(_value(json, 'archivoNombre')),
  );
}

class BackendUnreadMessages {
  final int idCaso;
  final int totalNoLeidos;

  const BackendUnreadMessages({
    required this.idCaso,
    required this.totalNoLeidos,
  });

  factory BackendUnreadMessages.fromJson(Map<String, dynamic> json) =>
      BackendUnreadMessages(
        idCaso: _int(_value(json, 'idCaso')),
        totalNoLeidos: _int(_value(json, 'totalNoLeidos')),
      );
}

class BackendDocument {
  final int idDocumento;
  final int idCaso;
  final String nombreArchivo;
  final String rutaArchivo;
  final String? tipoDocumento;
  final DateTime fechaSubida;

  /// 'pendiente_revision' | 'revisado' | 'requiere_correccion'
  final String estado;

  /// Nota del abogado cuando pide corrección.
  final String? motivoRechazo;
  final bool subidoPorCliente;

  const BackendDocument({
    required this.idDocumento,
    required this.idCaso,
    required this.nombreArchivo,
    required this.rutaArchivo,
    this.tipoDocumento,
    required this.fechaSubida,
    this.estado = 'revisado',
    this.motivoRechazo,
    this.subidoPorCliente = false,
  });

  factory BackendDocument.fromJson(Map<String, dynamic> json) =>
      BackendDocument(
        idDocumento: _int(_value(json, 'idDocumento')),
        idCaso: _int(_value(json, 'idCaso')),
        nombreArchivo: _string(_value(json, 'nombreArchivo')),
        rutaArchivo: _string(_value(json, 'rutaArchivo')),
        tipoDocumento: _nullableString(_value(json, 'tipoDocumento')),
        fechaSubida: _date(_value(json, 'fechaSubida')),
        estado: _nullableString(_value(json, 'estado')) ?? 'revisado',
        motivoRechazo: _nullableString(_value(json, 'motivoRechazo')),
        subidoPorCliente: _value(json, 'subidoPorCliente') == true,
      );
}

class BackendContract {
  final int idContrato;
  final int idCaso;
  final String textoContrato;
  final DateTime? fechaFirma;
  final String estadoContrato;
  final bool firmadoCliente;
  final String? firmaHash;

  const BackendContract({
    required this.idContrato,
    required this.idCaso,
    required this.textoContrato,
    this.fechaFirma,
    required this.estadoContrato,
    required this.firmadoCliente,
    this.firmaHash,
  });

  factory BackendContract.fromJson(Map<String, dynamic> json) =>
      BackendContract(
        idContrato: _int(_value(json, 'idContrato')),
        idCaso: _int(_value(json, 'idCaso')),
        textoContrato: _string(_value(json, 'textoContrato')),
        fechaFirma: _optionalDate(_value(json, 'fechaFirma')),
        estadoContrato: _string(_value(json, 'estadoContrato')),
        firmadoCliente: _value(json, 'firmadoCliente') == true,
        firmaHash: _nullableString(_value(json, 'firmaHash')),
      );
}

class BackendPayment {
  final int idPago;
  final int idCaso;
  final int idCliente;
  final double monto;
  final String metodoPago;
  final String referenciaTransaccion;
  final String estado;
  final DateTime fechaPago;

  const BackendPayment({
    required this.idPago,
    required this.idCaso,
    required this.idCliente,
    required this.monto,
    required this.metodoPago,
    required this.referenciaTransaccion,
    required this.estado,
    required this.fechaPago,
  });

  factory BackendPayment.fromJson(Map<String, dynamic> json) => BackendPayment(
    idPago: _int(_value(json, 'idPago')),
    idCaso: _int(_value(json, 'idCaso')),
    idCliente: _int(_value(json, 'idCliente')),
    monto: _double(_value(json, 'monto')),
    metodoPago: _string(_value(json, 'metodoPago')),
    referenciaTransaccion: _string(
      _value(json, 'referenciaTransaccion') ?? _value(json, 'referencia'),
    ),
    estado: _string(_value(json, 'estado')),
    fechaPago: _date(_value(json, 'fechaPago')),
  );
}

/// Cobro (factura) emitido por el abogado para un caso.
/// GET /api/casos/{idCaso}/facturas
class BackendInvoice {
  final int idFactura;
  final int idCaso;
  final String numeroFactura;
  final int totalCentavos;
  final String estadoFactura;
  final DateTime fechaEmision;
  final DateTime? fechaVencimiento;
  final DateTime? fechaPago;
  final String concepto;
  final bool esCobroAdicional;

  const BackendInvoice({
    required this.idFactura,
    required this.idCaso,
    required this.numeroFactura,
    required this.totalCentavos,
    required this.estadoFactura,
    required this.fechaEmision,
    required this.fechaVencimiento,
    required this.fechaPago,
    required this.concepto,
    required this.esCobroAdicional,
  });

  double get totalPesos => totalCentavos / 100;

  /// pendiente o vencida: el cliente todavía puede pagarla.
  bool get porPagar =>
      estadoFactura == 'pendiente' || estadoFactura == 'vencida';

  factory BackendInvoice.fromJson(Map<String, dynamic> json) => BackendInvoice(
    idFactura: _int(_value(json, 'idFactura')),
    idCaso: _int(_value(json, 'idCaso')),
    numeroFactura: _string(_value(json, 'numeroFactura')),
    totalCentavos: _int(_value(json, 'totalCentavos')),
    estadoFactura: _string(_value(json, 'estadoFactura')),
    fechaEmision: _date(_value(json, 'fechaEmision')),
    fechaVencimiento: _optionalDate(_value(json, 'fechaVencimiento')),
    fechaPago: _optionalDate(_value(json, 'fechaPago')),
    concepto: _string(_value(json, 'concepto')),
    esCobroAdicional: _value(json, 'esCobroAdicional') == true,
  );
}

/// Notificación real del usuario. GET /api/notificaciones
class BackendNotification {
  final int idNotificacion;
  final String tipoNotificacion;
  final String titulo;
  final String mensaje;
  final bool leida;
  final DateTime fechaCreacion;

  /// Caso al que se refiere, si el backend lo indica (columna id_caso).
  final int? idCasoReferencia;

  /// 'caso', 'solicitud', 'propuesta', 'factura', 'pago', 'cita', 'documento', 'mensaje'.
  final String? tipoReferencia;
  final int? idReferencia;

  const BackendNotification({
    required this.idNotificacion,
    required this.tipoNotificacion,
    required this.titulo,
    required this.mensaje,
    required this.leida,
    required this.fechaCreacion,
    this.idCasoReferencia,
    this.tipoReferencia,
    this.idReferencia,
  });

  /// Caso a abrir: el que manda el backend o, en avisos antiguos, el "Caso #N"
  /// que aparece en el mensaje.
  int? get idCaso {
    if (idCasoReferencia != null && idCasoReferencia! > 0) return idCasoReferencia;
    final match = RegExp(r'Caso #(\d+)').firstMatch(mensaje);
    return match == null ? null : int.tryParse(match.group(1)!);
  }

  factory BackendNotification.fromJson(Map<String, dynamic> json) =>
      BackendNotification(
        idNotificacion: _int(_value(json, 'idNotificacion')),
        tipoNotificacion: _string(_value(json, 'tipoNotificacion')),
        titulo: _string(_value(json, 'titulo')),
        mensaje: _string(_value(json, 'mensaje')),
        leida: _value(json, 'leida') == true,
        fechaCreacion: _date(_value(json, 'fechaCreacion')),
        idCasoReferencia: _optionalInt(_value(json, 'idCaso')),
        tipoReferencia: _nullableString(_value(json, 'tipoReferencia')),
        idReferencia: _optionalInt(_value(json, 'idReferencia')),
      );
}

class BackendAppointment {
  final int idCita;
  final int idCaso;
  final int idCliente;
  final int idAbogado;
  final DateTime fechaHora;
  final String? modalidad;
  final String? enlaceReunion;
  final String estadoCita;

  const BackendAppointment({
    required this.idCita,
    required this.idCaso,
    required this.idCliente,
    required this.idAbogado,
    required this.fechaHora,
    this.modalidad,
    this.enlaceReunion,
    required this.estadoCita,
  });

  factory BackendAppointment.fromJson(Map<String, dynamic> json) =>
      BackendAppointment(
        idCita: _int(_value(json, 'idCita')),
        idCaso: _int(_value(json, 'idCaso')),
        idCliente: _int(_value(json, 'idCliente')),
        idAbogado: _int(_value(json, 'idAbogado')),
        fechaHora: _date(
          _value(json, 'fechaHora') ?? _value(json, 'fechaHoraInicio'),
        ),
        modalidad: _nullableString(_value(json, 'modalidad')),
        enlaceReunion: _nullableString(_value(json, 'enlaceReunion')),
        estadoCita: _string(_value(json, 'estadoCita')),
      );
}

class BackendReview {
  final int idResena;
  final int idCaso;
  final int idCliente;
  final int idAbogado;
  final int calificacion;
  final String comentario;
  final DateTime fechaCreacion;

  const BackendReview({
    required this.idResena,
    required this.idCaso,
    required this.idCliente,
    required this.idAbogado,
    required this.calificacion,
    required this.comentario,
    required this.fechaCreacion,
  });

  factory BackendReview.fromJson(Map<String, dynamic> json) => BackendReview(
    idResena: _int(_value(json, 'idResena')),
    idCaso: _int(_value(json, 'idCaso')),
    idCliente: _int(_value(json, 'idCliente')),
    idAbogado: _int(_value(json, 'idAbogado')),
    calificacion: _int(_value(json, 'calificacion')),
    comentario: _string(_value(json, 'comentario')),
    fechaCreacion: _date(_value(json, 'fechaCreacion')),
  );
}

dynamic _value(Map<String, dynamic> json, String property) =>
    json[property] ??
    json['${property[0].toUpperCase()}${property.substring(1)}'] ??
    json[_snakeCase(property)];

String _snakeCase(String value) => value.replaceAllMapped(
  RegExp(r'[A-Z]'),
  (match) => '_${match[0]!.toLowerCase()}',
);

List<Map<String, dynamic>> _objects(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}

int _int(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _double(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

int? _optionalInt(dynamic value) => value == null ? null : _int(value);

DateTime? _optionalDate(dynamic value) => value == null ? null : _date(value);

DateTime _date(dynamic value) {
  final parsed = DateTime.tryParse(value?.toString() ?? '');
  if (parsed == null) {
    throw FormatException('Fecha de respuesta inválida: $value');
  }
  return parsed;
}

String _string(dynamic value) => value?.toString() ?? '';
String? _nullableString(dynamic value) => value?.toString();
