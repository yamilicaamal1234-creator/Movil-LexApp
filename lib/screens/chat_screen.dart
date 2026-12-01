import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/routes/app_routes.dart';
import '../core/theme/app_colors.dart';
import '../models/backend_models.dart';
import '../services/api_service.dart';
import '../services/backend_repository.dart';
import '../services/realtime_service.dart';
import '../core/validators/contact_validator.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, this.caseId});

  final int? caseId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  Future<_ConversationData>? _conversation;
  int? _caseId;
  bool _sending = false;

  // Tiempo real (SignalR): mensajes nuevos, leídos y "escribiendo…" de este caso.
  final List<StreamSubscription<Object?>> _subscriptions = [];
  String? _typingName;
  Timer? _typingTimer;
  DateTime _lastTypingSent = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    final realtime = context.read<RealtimeService>();
    unawaited(realtime.connect());
    _subscriptions.addAll([
      realtime.messages.listen((message) {
        if (message.idCaso != _caseId || !mounted) return;
        _clearTyping();
        unawaited(_refreshQuietly());
      }),
      realtime.connected.listen((_) => unawaited(_refreshQuietly())),
      realtime.readReceipts.listen((caseId) {
        if (caseId == _caseId) unawaited(_refreshQuietly());
      }),
      realtime.typing.listen((event) {
        if (event.caseId != _caseId || !mounted) return;
        _typingTimer?.cancel();
        setState(() {
          _typingName = event.name;
        });
        _typingTimer = Timer(const Duration(seconds: 4), _clearTyping);
      }),
    ]);
  }

  void _clearTyping() {
    _typingTimer?.cancel();
    if (mounted && _typingName != null) {
      setState(() {
        _typingName = null;
      });
    }
  }

  /// Avisa al abogado que estoy escribiendo (como máximo cada 2.5 s).
  void _onTextChanged(String value) {
    final caseId = _caseId;
    if (caseId == null || value.trim().isEmpty) return;
    final now = DateTime.now();
    if (now.difference(_lastTypingSent) < const Duration(milliseconds: 2500)) {
      return;
    }
    _lastTypingSent = now;
    unawaited(context.read<RealtimeService>().sendTyping(caseId));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_conversation != null) return;
    final arguments = ModalRoute.of(context)?.settings.arguments;
    final routeId = arguments is int
        ? arguments
        : arguments is Map
        ? int.tryParse(
            (arguments['caseId'] ?? arguments['idCaso'])?.toString() ?? '',
          )
        : null;
    _caseId = widget.caseId ?? routeId;
    _conversation = _loadConversation();
  }

  Future<_ConversationData> _loadConversation() async {
    final caseId = _caseId;
    if (caseId == null) {
      throw StateError('Selecciona un expediente para abrir el chat.');
    }
    final repository = context.read<BackendRepository>();
    if (!await ApiService().isLoggedIn()) {
      throw const AuthenticationRequiredException();
    }
    final detail = await repository.getCaseDetail(caseId);
    final messages = await repository.getMessages(caseId);
    final currentUserId = await _currentUserId();
    if (currentUserId == null) {
      throw StateError('No se pudo identificar la sesión activa.');
    }
    await repository.markMessagesRead(caseId);
    return _ConversationData(detail, messages, currentUserId);
  }

  Future<int?> _currentUserId() async {
    final user = await ApiService().getCurrentUser();
    final savedId = user?['idUsuario'] ?? user?['IdUsuario'];
    final parsedId = int.tryParse(savedId?.toString() ?? '');
    if (parsedId != null) return parsedId;

    final token = await ApiService().getToken();
    if (token == null) return null;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1]))),
      );
      if (payload is! Map) return null;
      for (final key in [
        'nameid',
        'sub',
        'http://schemas.xmlsoap.org/ws/2005/05/identity/claims/nameidentifier',
      ]) {
        final id = int.tryParse(payload[key]?.toString() ?? '');
        if (id != null) return id;
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  Future<void> _refresh() async {
    final conversation = await _loadConversation();
    if (!mounted) return;
    setState(() {
      _conversation = Future.value(conversation);
    });
  }

  /// Actualización automática: si falla por la señal, se queda lo que ya se ve.
  Future<void> _refreshQuietly() async {
    if (!mounted || _caseId == null) return;
    try {
      await _refresh();
    } catch (_) {}
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _sending) return;
    final warning = ContactValidator.findRestrictedContact(text);
    if (warning != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(warning)));
      return;
    }
    final caseId = _caseId;
    if (caseId == null) return;

    setState(() => _sending = true);
    try {
      await context.read<BackendRepository>().sendMessage(caseId, text);
      if (!mounted) return;
      _messageController.clear();
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          content: Text(ApiService.parseError(error)),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Elige un PDF o imagen y lo envía al chat (con el texto escrito, si hay).
  Future<void> _sendAttachment() async {
    final caseId = _caseId;
    if (caseId == null || _sending) return;
    final messenger = ScaffoldMessenger.of(context);
    final repository = context.read<BackendRepository>();
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
      dialogTitle: 'Adjuntar archivo',
    );
    final file = result?.files.firstOrNull;
    if (!mounted || file == null) return;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo leer el archivo.')),
      );
      return;
    }
    if (bytes.length > 10 * 1024 * 1024) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('El archivo no puede pesar más de 10 MB.'),
        ),
      );
      return;
    }
    final text = _messageController.text.trim();
    final warning = text.isEmpty
        ? null
        : ContactValidator.findRestrictedContact(text);
    if (warning != null) {
      messenger.showSnackBar(SnackBar(content: Text(warning)));
      return;
    }

    setState(() => _sending = true);
    try {
      await repository.sendAttachment(
        caseId,
        bytes: bytes,
        fileName: file.name,
        text: text,
      );
      if (!mounted) return;
      _messageController.clear();
      await _refresh();
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          content: Text(ApiService.parseError(error)),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Abre el adjunto de un mensaje con su enlace firmado.
  Future<void> _openAttachment(BackendMessage message) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final links = await context.read<BackendRepository>().getAttachmentUrl(
        message.idCaso,
        message.idMensaje,
      );
      final opened =
          links.url.isNotEmpty &&
          await launchUrl(
            Uri.parse(links.url),
            mode: LaunchMode.externalApplication,
          );
      if (!opened) {
        messenger.showSnackBar(
          const SnackBar(content: Text('No se pudo abrir el archivo.')),
        );
      }
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.red,
          content: Text(ApiService.parseError(error)),
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _typingTimer?.cancel();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_ConversationData>(
    future: _conversation,
    builder: (context, snapshot) {
      final data = snapshot.data;
      return Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data?.detail.nombreAbogado ?? 'Chat del expediente',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (_caseId != null)
                Text(
                  'Caso #$_caseId',
                  style: const TextStyle(fontSize: 12, color: AppColors.slate),
                ),
            ],
          ),
          actions: [
            if (_caseId != null)
              IconButton(
                tooltip: 'Ver expediente',
                onPressed: () => Navigator.pushNamed(
                  context,
                  AppRoutes.caseDetail,
                  arguments: _caseId,
                ),
                icon: const Icon(Icons.folder_open_outlined),
              ),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: snapshot.connectionState == ConnectionState.waiting
                  ? null
                  : _refresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: snapshot.connectionState == ConnectionState.waiting
            ? const Center(child: CircularProgressIndicator())
            : snapshot.hasError
            ? _errorState(snapshot.error)
            : Column(
                children: [
                  if (data!.detail.telefonoAbogado?.trim().isNotEmpty ?? false)
                    _LawyerPhone(phone: data.detail.telefonoAbogado!.trim()),
                  Expanded(
                    child: data.messages.isEmpty
                        ? const Center(
                            child: Text(
                              'Aún no hay mensajes. Inicia la conversación.',
                              style: TextStyle(color: AppColors.slate),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: data.messages.length,
                            itemBuilder: (context, index) {
                              final message = data.messages[index];
                              return _MessageBubble(
                                message: message,
                                isMine:
                                    message.idRemitente == data.currentUserId,
                                onOpenAttachment: () =>
                                    _openAttachment(message),
                              );
                            },
                          ),
                  ),
                  if (_typingName != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${_typingName!.isEmpty ? 'Tu abogado' : _typingName} está escribiendo…',
                          style: const TextStyle(
                            color: AppColors.emerald,
                            fontStyle: FontStyle.italic,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Adjuntar archivo',
                            onPressed: _sending ? null : _sendAttachment,
                            icon: const Icon(Icons.attach_file_rounded),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _messageController,
                              onChanged: _onTextChanged,
                              minLines: 1,
                              maxLines: 4,
                              textInputAction: TextInputAction.newline,
                              decoration: const InputDecoration(
                                hintText: 'Escribe un mensaje...',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            onPressed: _sending ? null : _sendMessage,
                            icon: _sending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      );
    },
  );

  Widget _errorState(Object? error) {
    final message = error is AuthenticationRequiredException
        ? error.message
        : ApiService.parseError(error);
    final requiresLogin = error is AuthenticationRequiredException;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: requiresLogin
                  ? () => Navigator.pushNamedAndRemoveUntil(
                      context,
                      AppRoutes.login,
                      (_) => false,
                    )
                  : _refresh,
              child: Text(requiresLogin ? 'Iniciar sesión' : 'Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationData {
  const _ConversationData(this.detail, this.messages, this.currentUserId);

  final BackendCaseDetail detail;
  final List<BackendMessage> messages;
  final int currentUserId;
}

/// Número del abogado, solo informativo: en LexApp no hay llamadas. Llega vacío
/// si el abogado desactivó "Mostrar mi teléfono a mis clientes".
class _LawyerPhone extends StatelessWidget {
  const _LawyerPhone({required this.phone});

  final String phone;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: AppColors.surface,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    child: Text(
      'Teléfono del abogado: $phone',
      style: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.onOpenAttachment,
  });

  final BackendMessage message;
  final bool isMine;
  final VoidCallback onOpenAttachment;

  @override
  Widget build(BuildContext context) => Align(
    alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.78,
      ),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isMine ? AppColors.emerald : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: isMine ? null : Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (message.archivoUrl != null && message.archivoUrl!.isNotEmpty) ...[
            InkWell(
              onTap: onOpenAttachment,
              borderRadius: BorderRadius.circular(8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    (message.archivoNombre ?? '').toLowerCase().endsWith('.pdf')
                        ? Icons.picture_as_pdf_rounded
                        : Icons.image_rounded,
                    color: isMine ? AppColors.white : AppColors.emerald,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      message.archivoNombre ?? 'Archivo',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isMine ? AppColors.white : AppColors.emerald,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (message.mensajeTexto != message.archivoNombre)
              const SizedBox(height: 6),
          ],
          // Si solo se mandó el archivo, el texto es su nombre: no se repite.
          if (message.mensajeTexto != message.archivoNombre)
            Text(
              message.mensajeTexto,
              style: TextStyle(
                color: isMine ? AppColors.white : AppColors.textPrimary,
              ),
            ),
          const SizedBox(height: 4),
          Text(
            '${message.fechaHora.toLocal().hour.toString().padLeft(2, '0')}:'
            '${message.fechaHora.toLocal().minute.toString().padLeft(2, '0')}',
            style: TextStyle(
              fontSize: 10,
              color: isMine ? Colors.white70 : AppColors.slate,
            ),
          ),
        ],
      ),
    ),
  );
}
