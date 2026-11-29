import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lexapp/core/theme/app_theme.dart';
import 'package:lexapp/core/network/api_client.dart';
import 'package:lexapp/models/backend_models.dart';
import 'package:lexapp/screens/home_screen.dart';
import 'package:lexapp/services/app_data_service.dart';
import 'package:lexapp/services/backend_repository.dart';
import 'package:lexapp/services/realtime_service.dart';
import 'package:provider/provider.dart';

void main() {
  test('LexApp themes use semantic colors for both brightness modes', () {
    expect(AppTheme.light.scaffoldBackgroundColor, const Color(0xFFF8FAFC));
    expect(AppTheme.light.cardColor, Colors.white);
    expect(AppTheme.light.colorScheme.primary, const Color(0xFF00B87B));
    expect(AppTheme.dark.scaffoldBackgroundColor, const Color(0xFF071324));
    expect(AppTheme.dark.cardColor, const Color(0xFF112240));
    expect(AppTheme.dark.colorScheme.primary, const Color(0xFF00B87B));
  });

  testWidgets('LexApp dashboard renders', (tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AppDataService()),
          Provider<BackendRepository>(create: (_) => _FakeBackendRepository()),
          Provider<RealtimeService>(create: (_) => _FakeRealtimeService()),
        ],
        child: const MaterialApp(home: Scaffold(body: HomeScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hola, Ana'), findsOneWidget);
    expect(find.text('Buscar abogado'), findsOneWidget);
    expect(find.text('Caso #17'), findsOneWidget);
  });
}

/// Sin conexión real al hub en las pruebas.
class _FakeRealtimeService extends RealtimeService {
  _FakeRealtimeService() : super(ApiClient());

  @override
  Future<void> connect() async {}
}

class _FakeBackendRepository extends BackendRepository {
  _FakeBackendRepository() : super(ApiClient());

  @override
  Future<List<BackendCase>> getCases() async => [
    BackendCase(
      idCaso: 17,
      idCliente: 3,
      nombreCliente: 'Ana Pérez',
      idAbogado: 8,
      nombreAbogado: 'Lic. Luis Ruiz',
      titulo: 'Asesoría laboral',
      estadoCaso: 'en_progreso',
      progresoPorcentaje: 40,
      fechaCreacion: DateTime.utc(2026, 4, 3),
    ),
  ];

  @override
  Future<List<BackendAppointment>> getAppointments() async => [];
}
