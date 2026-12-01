import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/routes/app_routes.dart';
import '../core/theme/app_colors.dart';
import '../models/backend_models.dart';
import '../models/lexapp_models.dart';
import '../services/api_service.dart';
import '../services/app_data_service.dart';
import '../services/backend_repository.dart';
import '../services/realtime_service.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  List<StreamSubscription<Object?>> _realtimeSubs = const [];
  String filter = 'Todos';
  final searchController = TextEditingController();
  bool _loading = true;
  bool _authenticationRequired = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadConversations();
    // Tiempo real: un mensaje nuevo o leído actualiza la lista (último mensaje y no leídos).
    final realtime = context.read<RealtimeService>();
    unawaited(realtime.connect());
    _realtimeSubs = [
      realtime.messages.listen((_) {
        if (mounted) _loadConversations();
      }),
      realtime.connected.listen((_) {
        if (mounted) _loadConversations();
      }),
      realtime.readReceipts.listen((_) {
        if (mounted) _loadConversations();
      }),
    ];
  }

  @override
  void dispose() {
    for (final subscription in _realtimeSubs) {
      subscription.cancel();
    }
    searchController.dispose();
    super.dispose();
  }

  Future<void> _loadConversations() async {
    setState(() {
      _loading = true;
      _error = null;
      _authenticationRequired = false;
    });
    if (!await ApiService().isLoggedIn()) {
      if (!mounted) return;
      context.read<AppDataService>().replaceConversations([]);
      setState(() {
        _authenticationRequired = true;
        _loading = false;
      });
      return;
    }

    try {
      if (!mounted) return;
      final appData = context.read<AppDataService>();
      final repository = context.read<BackendRepository>();
      final cases = await repository.getCases();
      final conversations = await Future.wait(
        cases.map((caseItem) => _loadConversation(repository, caseItem)),
      );
      if (!mounted) return;
      appData.replaceConversations(conversations);
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = ApiService.parseError(error);
      });
    }
  }

  Future<ConversationModel> _loadConversation(
    BackendRepository repository,
    BackendCase caseItem,
  ) async {
    final messagesFuture = repository.getMessages(caseItem.idCaso);
    final unreadFuture = repository.getUnreadMessages(caseItem.idCaso);
    final messages = await messagesFuture;
    final unread = await unreadFuture;
    final latest = messages.isEmpty ? null : messages.last;
    final state = caseItem.estadoCaso.toLowerCase().replaceAll('_', '');

    return ConversationModel(
      caseId: caseItem.idCaso,
      lawyer: caseItem.nombreAbogado,
      caseNumber: 'Caso #${caseItem.idCaso}',
      time: latest == null ? '' : _formatTime(latest.fechaHora.toLocal()),
      preview: latest?.mensajeTexto ?? 'Sin mensajes todavía',
      unreadCount: unread.totalNoLeidos,
      online: false,
      isActive: state != 'cerrado' && state != 'cancelado',
    );
  }

  String _formatTime(DateTime date) {
    final now = DateTime.now();
    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    }
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppDataService>(
      builder: (context, data, _) {
        final query = searchController.text.trim().toLowerCase();
        final visible = data.conversations.where((conversation) {
          if (filter == 'No leídos' && conversation.unreadCount == 0) {
            return false;
          }
          if (filter == 'Archivados') return false;
          if (filter == 'Casos activos' && !conversation.isActive) {
            return false;
          }
          if (query.isEmpty) return true;
          return conversation.lawyer.toLowerCase().contains(query) ||
              conversation.caseNumber.toLowerCase().contains(query) ||
              conversation.preview.toLowerCase().contains(query);
        }).toList();
        final unread = data.totalUnreadMessages;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Mensajes',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  unread == 0 ? 'Al día' : '$unread nuevos',
                  style: TextStyle(
                    fontSize: 12,
                    color: unread == 0 ? AppColors.slate : AppColors.emerald,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                onPressed: _loading ? null : _loadConversations,
                tooltip: 'Actualizar',
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : _authenticationRequired
              ? _signInPrompt(context)
              : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadConversations,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: TextField(
                        controller: searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Buscar conversaciones',
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 52,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        children: ['Todos', 'No leídos', 'Casos activos']
                            .map(
                              (label) => Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(label),
                                  selected: filter == label,
                                  selectedColor: AppColors.emerald,
                                  labelStyle: TextStyle(
                                    color: filter == label
                                        ? AppColors.white
                                        : AppColors.slate,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  onSelected: (_) =>
                                      setState(() => filter = label),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    Expanded(
                      child: visible.isEmpty
                          ? const Center(
                              child: Text(
                                'No hay conversaciones para mostrar',
                                style: TextStyle(color: AppColors.slate),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _loadConversations,
                              child: ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: visible.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, index) {
                                  final conversation = visible[index];
                                  return Card(
                                    child: ListTile(
                                      contentPadding: const EdgeInsets.all(12),
                                      leading: const CircleAvatar(
                                        radius: 27,
                                        child: Icon(Icons.person),
                                      ),
                                      title: Text(
                                        conversation.lawyer,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            conversation.caseNumber,
                                            style: const TextStyle(
                                              color: AppColors.emerald,
                                              fontSize: 11,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            conversation.preview,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: AppColors.slate,
                                            ),
                                          ),
                                        ],
                                      ),
                                      trailing: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            conversation.time,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.slate,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          if (conversation.unreadCount > 0)
                                            CircleAvatar(
                                              radius: 10,
                                              backgroundColor:
                                                  AppColors.emerald,
                                              child: Text(
                                                '${conversation.unreadCount}',
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  color: AppColors.white,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            )
                                          else
                                            const Icon(
                                              Icons.done_all,
                                              size: 16,
                                              color: AppColors.blue,
                                            ),
                                        ],
                                      ),
                                      onTap: () => Navigator.pushNamed(
                                        context,
                                        AppRoutes.chat,
                                        arguments: {
                                          'caseId': conversation.caseId,
                                        },
                                      ).then((_) => _loadConversations()),
                                    ),
                                  );
                                },
                              ),
                            ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _signInPrompt(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.lock_outline, size: 48, color: AppColors.slate),
        const SizedBox(height: 12),
        const Text('Inicia sesión para consultar tus conversaciones.'),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: () => Navigator.pushNamedAndRemoveUntil(
            context,
            AppRoutes.login,
            (_) => false,
          ),
          child: const Text('Iniciar sesión'),
        ),
      ],
    ),
  );
}
