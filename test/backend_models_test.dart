import 'package:flutter_test/flutter_test.dart';
import 'package:lexapp/models/backend_models.dart';

void main() {
  test('case DTO properties deserialize using backend camel-case names', () {
    final item = BackendCase.fromJson({
      'idCaso': 17,
      'idCliente': 3,
      'nombreCliente': 'Ana Pérez',
      'idAbogado': 8,
      'nombreAbogado': 'Lic. Luis Ruiz',
      'titulo': 'Asesoría laboral',
      'estadoCaso': 'en_progreso',
      'costoTotalCentavos': 12500,
      'progresoPorcentaje': 40,
      'fechaCreacion': '2026-04-03T10:15:00Z',
    });

    expect(item.idCaso, 17);
    expect(item.nombreAbogado, 'Lic. Luis Ruiz');
    expect(item.estadoCaso, 'en_progreso');
    expect(item.costoTotalPesos, 125);
    expect(item.progresoPorcentaje, 40);
  });

  test('chat and timeline DTOs map exact backend property names', () {
    final message = BackendMessage.fromJson({
      'IdMensaje': 91,
      'IdCaso': 17,
      'IdRemitente': 5,
      'NombreRemitente': 'Ana Pérez',
      'MensajeTexto': 'Ya adjunté los documentos.',
      'FechaHora': '2026-04-03T10:15:00Z',
      'Leido': true,
      'TipoMensaje': 'texto',
      'ArchivoUrl': null,
      'ArchivoNombre': null,
    });
    final timeline = BackendTimeline.fromJson({
      'IdCaso': 17,
      'TituloCaso': 'Asesoría laboral',
      'Eventos': [
        {
          'TipoEvento': 'mensaje',
          'IdEvento': 91,
          'FechaHora': '2026-04-03T10:15:00Z',
          'Descripcion': 'Ana Pérez envió un mensaje',
          'Metadata': {'Preview': 'Ya adjunté los documentos.'},
        },
      ],
    });

    expect(message.idCaso, 17);
    expect(message.mensajeTexto, 'Ya adjunté los documentos.');
    expect(message.leido, isTrue);
    expect(timeline.eventos.single.tipoEvento, 'mensaje');
    expect(
      timeline.eventos.single.metadata['Preview'],
      'Ya adjunté los documentos.',
    );
  });

  test('payment and appointment DTOs map real API references and links', () {
    final payment = BackendPayment.fromJson({
      'IdPago': 34,
      'IdCaso': 17,
      'IdCliente': 3,
      'Monto': 850.50,
      'MetodoPago': 'tarjeta',
      'Referencia': 'LEX-PAY-unique-reference',
      'Estado': 'pagado',
      'FechaPago': '2026-04-03T10:15:00Z',
    });
    final appointment = BackendAppointment.fromJson({
      'IdCita': 9,
      'IdCaso': 17,
      'IdCliente': 3,
      'IdAbogado': 8,
      'FechaHora': '2026-04-04T10:15:00Z',
      'Modalidad': 'virtual',
      'EnlaceReunion': 'https://meet.jit.si/LexApp-Caso-17-a1b2c3',
      'EstadoCita': 'pendiente',
    });

    expect(payment.referenciaTransaccion, 'LEX-PAY-unique-reference');
    expect(payment.idCaso, 17);
    expect(payment.monto, 850.5);
    expect(appointment.fechaHora, DateTime.parse('2026-04-04T10:15:00Z'));
    expect(
      appointment.enlaceReunion,
      'https://meet.jit.si/LexApp-Caso-17-a1b2c3',
    );
  });
}
