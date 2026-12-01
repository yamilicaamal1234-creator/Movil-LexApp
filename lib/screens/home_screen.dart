import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/routes/app_routes.dart';
import '../core/theme/app_colors.dart';
import '../models/backend_models.dart';
import '../services/api_service.dart';
import '../services/app_data_service.dart';
import '../services/backend_repository.dart';
import '../services/notification_sync.dart';
import '../services/realtime_service.dart';
import 'main_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<_HomeData> _homeData;
  StreamSubscription<void>? _notificationsSub;
  StreamSubscription<void>? _connectedSub;

  @override
  void initState() {
    super.initState();
    _homeData = _loadHomeData();
    // Tiempo real: se conecta al entrar a la app y la campana se actualiza sola.
    final realtime = context.read<RealtimeService>();
    final repository = context.read<BackendRepository>();
    final appData = context.read<AppDataService>();
    unawaited(realtime.connect());
    _notificationsSub = realtime.notifications.listen(
      (_) => unawaited(syncNotifications(repository, appData)),
    );
    _connectedSub = realtime.connected.listen(
      (_) => unawaited(syncNotifications(repository, appData)),
    );
  }

  @override
  void dispose() {
    _notificationsSub?.cancel();
    _connectedSub?.cancel();
    super.dispose();
  }

  Future<_HomeData> _loadHomeData() async {
    final repository = context.read<BackendRepository>();
    final results = await Future.wait([
      repository.getCases(),
      repository.getAppointments(),
    ]);
    final cases = results[0] as List<BackendCase>;
    final appointments = results[1] as List<BackendAppointment>;
    if (!mounted) return _HomeData(cases, appointments);
    final appData = context.read<AppDataService>();
    // Punto de la campana: notificaciones reales del backend (no bloquea el inicio).
    unawaited(syncNotifications(repository, appData));
    final name = cases.firstOrNull?.nombreCliente.trim();
    appData.updateProfile(
      appData.user.copyWith(
        name: name == null || name.isEmpty ? 'Cliente' : name.split(' ').first,
      ),
    );
    return _HomeData(cases, appointments);
  }

  Future<void> _refresh() async {
    final homeData = _loadHomeData();
    setState(() {
      _homeData = homeData;
    });
    await homeData;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return FutureBuilder<_HomeData>(
      future: _homeData,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    ApiService.parseError(snapshot.error),
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _refresh,
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final cases = snapshot.data!.cases
            .where(
              (caseItem) =>
                  caseItem.estadoCaso != 'cerrado' &&
                  caseItem.estadoCaso != 'cancelado',
            )
            .toList();
        // Incluye la cita en curso (empezó hace menos de 2 horas) para poder entrar tarde.
        final now = DateTime.now().subtract(const Duration(hours: 2));
        final appointment = snapshot.data!.appointments
            .where(
              (item) =>
                  item.fechaHora.toLocal().isAfter(now) &&
                  (item.estadoCita == 'pendiente' ||
                      item.estadoCita == 'confirmada'),
            )
            .firstOrNull;

        return SafeArea(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.emerald,
                              width: 2,
                            ),
                            color: theme.colorScheme.surfaceContainerHighest,
                          ),
                          child: Icon(
                            Icons.person,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Hola, ${context.watch<AppDataService>().user.name.trim().split(' ').first}',
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                ),
                              ),
                              Text(
                                'Cliente verificado • Todo en orden',
                                style: TextStyle(
                                  color: AppColors.emerald,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pushNamed(
                            context,
                            AppRoutes.notifications,
                          ),
                          icon: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(
                                Icons.notifications_none_rounded,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                              Consumer<AppDataService>(
                                builder: (context, data, _) {
                                  if (!data.hasUnreadNotifications) {
                                    return const SizedBox.shrink();
                                  }
                                  return Positioned(
                                    right: -1,
                                    top: -1,
                                    child: Container(
                                      width: 9,
                                      height: 9,
                                      decoration: const BoxDecoration(
                                        color: AppColors.emerald,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.navySoft : AppColors.navy,
                        borderRadius: BorderRadius.circular(16),
                        border: isDark
                            ? Border.all(color: AppColors.darkBorder)
                            : null,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Encuentra tu abogado digital',
                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: const [
                              _HomeChip('Mercantil'),
                              _HomeChip('Laboral'),
                              _HomeChip('Inmobiliario'),
                              _HomeChip('Fiscal'),
                            ],
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            onPressed: () =>
                                Navigator.pushNamed(context, AppRoutes.search),
                            icon: const Icon(Icons.search_rounded),
                            label: const Text('Buscar abogado'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Estado actual',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                if (appointment == null)
                                  Column(
                                    children: [
                                      const Text(
                                        'No tienes citas programadas próximamente.',
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 12),
                                      ElevatedButton.icon(
                                        onPressed: () async {
                                          await Navigator.pushNamed(
                                            context,
                                            AppRoutes.appointment,
                                          );
                                          if (mounted) await _refresh();
                                        },
                                        icon: const Icon(Icons.event_available),
                                        label: const Text('Agendar consulta'),
                                      ),
                                    ],
                                  )
                                else
                                  Row(
                                    children: [
                                      const CircleAvatar(
                                        radius: 28,
                                        child: Icon(Icons.person, size: 34),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Próxima cita',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'Caso #${appointment.idCaso} · '
                                              '${_formatDate(appointment.fechaHora)}',
                                              style: TextStyle(
                                                color: isDark
                                                    ? AppColors.darkSlate
                                                    : AppColors.slate,
                                                fontSize: 12,
                                              ),
                                            ),
                                            Text(
                                              appointment.modalidad ??
                                                  'Consulta',
                                              style: const TextStyle(
                                                color: AppColors.emerald,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () => _joinAppointment(
                                          context,
                                          appointment,
                                        ),
                                        icon: const Icon(
                                          Icons.videocam_rounded,
                                          color: AppColors.emerald,
                                        ),
                                      ),
                                    ],
                                  ),
                                if (appointment != null) ...[
                                  const SizedBox(height: 12),
                                  ElevatedButton(
                                    onPressed: () =>
                                        _joinAppointment(context, appointment),
                                    child: const Text('Entrar a la sala'),
                                  ),
                                  const SizedBox(height: 6),
                                  TextButton.icon(
                                    onPressed: () =>
                                        _cancelAppointment(appointment),
                                    icon: const Icon(
                                      Icons.event_busy_outlined,
                                      color: AppColors.red,
                                    ),
                                    label: const Text(
                                      'Cancelar cita',
                                      style: TextStyle(color: AppColors.red),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Casos en curso',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 10),
                                if (cases.isEmpty)
                                  const Text('No tienes casos activos.')
                                else
                                  for (
                                    var index = 0;
                                    index < cases.length;
                                    index++
                                  )
                                    Padding(
                                      padding: EdgeInsets.only(
                                        top: index == 0 ? 0 : 8,
                                      ),
                                      child: InkWell(
                                        onTap: () => Navigator.pushNamed(
                                          context,
                                          AppRoutes.caseDetail,
                                          arguments: cases[index].idCaso,
                                        ),
                                        child: _progress(
                                          'Caso #${cases[index].idCaso}',
                                          ((cases[index].progresoPorcentaje ??
                                                      0) /
                                                  100)
                                              .clamp(0.0, 1.0)
                                              .toDouble(),
                                        ),
                                      ),
                                    ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: _quick(
                            context,
                            Icons.work_outline,
                            'Mis casos',
                            '${cases.length} activos',
                            AppRoutes.shell,
                            1,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _quick(
                            context,
                            Icons.chat_bubble_outline,
                            'Mensajes',
                            '${context.watch<AppDataService>().totalUnreadMessages} '
                                'no leídos',
                            AppRoutes.shell,
                            2,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _quick(
                            context,
                            Icons.description_outlined,
                            'Documentos',
                            'Ver archivos',
                            AppRoutes.documents,
                            null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Actividad reciente',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        appointment != null
                            ? _activity(
                                context,
                                'Próxima cita',
                                'Caso #${appointment.idCaso} · '
                                    '${_formatDate(appointment.fechaHora)}',
                                AppColors.emerald,
                                AppRoutes.waitingRoom,
                                'Ver',
                                onTapCustom: () =>
                                    _joinAppointment(context, appointment),
                              )
                            : const Card(
                                child: ListTile(
                                  leading: Icon(
                                    Icons.history,
                                    color: AppColors.slate,
                                  ),
                                  title: Text('Sin actividad reciente'),
                                ),
                              ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Pide confirmación y cancela la cita; el abogado recibe el aviso.
  Future<void> _cancelAppointment(BackendAppointment appointment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancelar cita'),
        content: Text(
          '¿Cancelar la cita del caso #${appointment.idCaso} '
          'del ${_formatDate(appointment.fechaHora)}? '
          'Se avisará a tu abogado.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Sí, cancelar',
              style: TextStyle(color: AppColors.red),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<BackendRepository>().cancelAppointment(
        appointment.idCaso,
        appointment.idCita,
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('La cita se canceló.')),
      );
      await _refresh();
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(ApiService.parseError(error)),
          backgroundColor: AppColors.red,
        ),
      );
    }
  }

  Future<void> _joinAppointment(
    BuildContext context,
    BackendAppointment appointment,
  ) async {
    // La videollamada es solo para citas virtuales.
    if (appointment.modalidad?.toLowerCase() == 'presencial') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Esta cita es presencial: no tiene videollamada.'),
        ),
      );
      return;
    }
    var link = appointment.enlaceReunion;
    // Citas antiguas sin enlace: el backend genera la sala (la misma para el abogado).
    if (link == null || link.isEmpty) {
      try {
        link = await context.read<BackendRepository>().getMeetingRoom(
          appointment.idCaso,
          appointment.idCita,
        );
      } catch (_) {
        link = null;
      }
      if (!context.mounted) return;
    }
    if (link != null && link.isNotEmpty) {
      try {
        final opened = await launchUrl(
          Uri.parse(link),
          mode: LaunchMode.externalApplication,
        );
        if (opened || !context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo abrir el enlace de la cita.'),
          ),
        );
      } catch (error) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ApiService.parseError(error))));
      }
      return;
    }
    if (!context.mounted) return;
    Navigator.pushNamed(
      context,
      AppRoutes.waitingRoom,
      arguments: {'caseId': appointment.idCaso},
    );
  }

  static String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year} ${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  Widget _progress(String label, double value) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(
            '${(value * 100).round()}%',
            style: const TextStyle(
              color: AppColors.emerald,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          value: value,
          minHeight: 7,
          color: AppColors.emerald,
        ),
      ),
    ],
  );

  Widget _quick(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    String route,
    int? tab,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return InkWell(
      onTap: () {
        if (tab != null) {
          MainScreen.switchTab(context, tab);
        } else {
          Navigator.pushNamed(context, route);
        }
      },
      child: Container(
        height: 112,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.colorScheme.outline),
          boxShadow: const [
            BoxShadow(
              color: Color(0x08000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.emerald),
            const SizedBox(height: 7),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color:
                    theme.textTheme.bodyLarge?.color ??
                    (isDark ? AppColors.white : AppColors.navy),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                color: isDark ? AppColors.darkSlate : AppColors.slate,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _activity(
    BuildContext context,
    String title,
    String subtitle,
    Color color,
    String route,
    String? action, {
    VoidCallback? onTapCustom,
  }) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      onTap: onTapCustom ?? () => Navigator.pushNamed(context, route),
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.12),
        child: Icon(Icons.description_outlined, color: color, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 11,
          color: Theme.of(context).brightness == Brightness.dark
              ? AppColors.darkSlate
              : AppColors.slate,
        ),
      ),
      trailing: action == null
          ? const Icon(Icons.chevron_right, size: 18)
          : TextButton(
              onPressed:
                  onTapCustom ?? () => Navigator.pushNamed(context, route),
              child: Text(action),
            ),
    ),
  );
}

class _HomeData {
  const _HomeData(this.cases, this.appointments);

  final List<BackendCase> cases;
  final List<BackendAppointment> appointments;
}

class _HomeChip extends StatelessWidget {
  final String label;
  const _HomeChip(this.label);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0x22FFFFFF),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0x55FFFFFF)),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: AppColors.white,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
