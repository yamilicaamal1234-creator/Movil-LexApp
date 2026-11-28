import '../core/routes/app_routes.dart';
import '../models/backend_models.dart';
import '../models/lexapp_models.dart';
import 'app_data_service.dart';
import 'backend_repository.dart';

/// Descarga las notificaciones reales del backend y las deja en [AppDataService]
/// (lo usan la campana del inicio y la pantalla de notificaciones).
/// Si falla, no rompe la pantalla que la llamó: conserva las que ya había.
Future<void> syncNotifications(
  BackendRepository repository,
  AppDataService appData,
) async {
  try {
    final items = await repository.getNotifications();
    appData.replaceNotifications(items.map(_toAppNotification).toList());
  } catch (_) {
    // Sin red o sin sesión: se queda la lista anterior.
  }
}

AppNotificationModel _toAppNotification(BackendNotification item) {
  final caseId = item.idCaso;
  final String route;
  final Object? arguments;
  switch (item.tipoNotificacion) {
    case 'nuevo_cobro':
      route = AppRoutes.additionalCharge;
      arguments = caseId == null ? null : {'caseId': caseId};
      break;
    // Mis casos → pestaña Propuestas (2) o Solicitudes (1).
    case 'nueva_propuesta':
      route = AppRoutes.m12Cases;
      arguments = {'tab': 2};
      break;
    case 'solicitud_rechazada':
      route = AppRoutes.m12Cases;
      arguments = {'tab': 1};
      break;
    default:
      route = caseId == null ? '' : AppRoutes.caseDetail;
      arguments = caseId;
  }
  return AppNotificationModel(
    id: item.idNotificacion,
    title: item.titulo,
    subtitle: item.mensaje,
    route: route,
    arguments: arguments,
    read: item.leida,
  );
}
