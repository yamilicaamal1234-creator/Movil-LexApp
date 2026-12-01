import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/routes/app_routes.dart';
import '../core/theme/app_colors.dart';
import '../models/backend_models.dart';
import '../services/api_service.dart';
import '../services/backend_repository.dart';

class CaseDetailScreen extends StatefulWidget {
  const CaseDetailScreen({super.key, this.caseId});

  final int? caseId;

  @override
  State<CaseDetailScreen> createState() => _CaseDetailScreenState();
}

class _CaseDetailScreenState extends State<CaseDetailScreen> {
  late Future<_CaseDetailData> _details;
  int? _caseId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_caseId != null) return;
    final arguments = ModalRoute.of(context)?.settings.arguments;
    final routeId = arguments is int
        ? arguments
        : arguments is Map
        ? int.tryParse(
            (arguments['caseId'] ?? arguments['idCaso'])?.toString() ?? '',
          )
        : null;
    _caseId = widget.caseId ?? routeId;
    _details = _loadDetails(_caseId);
  }

  Future<_CaseDetailData> _loadDetails(int? id) async {
    if (id == null) {
      throw StateError('No se indicó el identificador del expediente.');
    }
    final repository = context.read<BackendRepository>();
    if (!await ApiService().isLoggedIn()) {
      throw const AuthenticationRequiredException();
    }
    final detail = await repository.getCaseDetail(id);
    final timeline = await repository.getTimeline(id);
    final documents = await repository.getDocuments(id);
    return _CaseDetailData(detail, timeline, documents);
  }

  void _reload() => setState(() {
    _details = _loadDetails(_caseId);
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        'Detalle del expediente',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      actions: [
        IconButton(
          onPressed: _reload,
          tooltip: 'Actualizar',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<_CaseDetailData>(
      future: _details,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          final message = snapshot.error is AuthenticationRequiredException
              ? (snapshot.error as AuthenticationRequiredException).message
              : ApiService.parseError(snapshot.error);
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(message, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  if (snapshot.error is AuthenticationRequiredException)
                    ElevatedButton(
                      onPressed: () => Navigator.pushNamedAndRemoveUntil(
                        context,
                        AppRoutes.login,
                        (_) => false,
                      ),
                      child: const Text('Iniciar sesión'),
                    )
                  else
                    ElevatedButton(
                      onPressed: _reload,
                      child: const Text('Reintentar'),
                    ),
                ],
              ),
            ),
          );
        }

        final data = snapshot.data!;
        final detail = data.detail;
        final progress = ((detail.progresoPorcentaje ?? 0) / 100)
            .clamp(0.0, 1.0)
            .toDouble();
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                detail.titulo,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Expediente #${detail.idCaso} · ${detail.estadoCaso.replaceAll('_', ' ')}',
                style: const TextStyle(color: AppColors.slate),
              ),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Progreso · ${detail.progresoPorcentaje ?? 0}%',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        color: AppColors.emerald,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Abogado: ${detail.nombreAbogado}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (detail.descripcion?.isNotEmpty == true) ...[
                        const SizedBox(height: 12),
                        Text(detail.descripcion!),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        'Creado: ${_formatDate(detail.fechaCreacion)} · '
                        'Actualizado: ${_formatDate(detail.updatedAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.slate,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Historial del expediente',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (data.timeline.eventos.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Aún no hay eventos en el historial.',
                      style: TextStyle(color: AppColors.slate),
                    ),
                  ),
                )
              else
                ...data.timeline.eventos.map(
                  (event) => Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.emerald.withValues(
                          alpha: 0.12,
                        ),
                        child: Icon(
                          _eventIcon(event.tipoEvento),
                          color: AppColors.emerald,
                        ),
                      ),
                      title: Text(
                        event.descripcion,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(_formatDate(event.fechaHora)),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Documentos',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      await Navigator.pushNamed(
                        context,
                        AppRoutes.documents,
                        arguments: {'caseId': detail.idCaso},
                      );
                      if (mounted) _reload();
                    },
                    icon: const Icon(Icons.upload_file_rounded),
                    label: const Text('Subir'),
                  ),
                ],
              ),
              if (data.documents.isEmpty)
                const ListTile(
                  leading: Icon(Icons.folder_open_outlined),
                  title: Text('No hay documentos asociados.'),
                )
              else
                ...data.documents.map(
                  (document) => ListTile(
                    leading: const Icon(
                      Icons.description_outlined,
                      color: AppColors.emerald,
                    ),
                    title: Text(document.nombreArchivo),
                    subtitle: Text(switch (document.estado) {
                      'pendiente_revision' => 'Pendiente de revisión',
                      'requiere_correccion' =>
                        'Requiere corrección: ${document.motivoRechazo ?? ''}',
                      _ => document.tipoDocumento ?? 'Documento',
                    }),
                    onTap: () => _openDocument(document, download: false),
                    trailing: IconButton(
                      tooltip: 'Descargar',
                      icon: const Icon(
                        Icons.download_rounded,
                        color: AppColors.emerald,
                      ),
                      onPressed: () => _openDocument(document, download: true),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () => Navigator.pushNamed(
                  context,
                  AppRoutes.chat,
                  arguments: {'caseId': detail.idCaso},
                ),
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Contactar abogado'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => Navigator.pushNamed(
                  context,
                  AppRoutes.contract,
                  arguments: {'caseId': detail.idCaso},
                ),
                icon: const Icon(Icons.description_outlined),
                label: const Text('Ver contrato'),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.pushNamed(
                  context,
                  AppRoutes.appointment,
                  arguments: detail.idCaso,
                ),
                icon: const Icon(Icons.event_available_outlined),
                label: const Text('Agendar cita'),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.pushNamed(
                  context,
                  AppRoutes.payment,
                  arguments: {
                    'caseId': detail.idCaso,
                    if (detail.costoTotalPesos != null)
                      'amount': detail.costoTotalPesos,
                  },
                ),
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Pagar honorarios'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await Navigator.pushNamed(
                    context,
                    AppRoutes.additionalCharge,
                    arguments: {'caseId': detail.idCaso},
                  );
                  if (mounted) _reload();
                },
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Cobros pendientes'),
              ),
              if (detail.estadoCaso != 'cerrado' &&
                  detail.estadoCaso != 'cancelado')
                ElevatedButton.icon(
                  onPressed: () => _finalizeCase(detail),
                  icon: const Icon(Icons.rate_review_outlined),
                  label: const Text('Finalizar y calificar caso'),
                )
              // Si el abogado cerró el caso, el cliente todavía puede calificarlo
              // (el backend responde "ya fue calificado" si ya lo hizo).
              else if (detail.estadoCaso == 'cerrado')
                ElevatedButton.icon(
                  onPressed: () => _finalizeCase(detail, soloCalificar: true),
                  icon: const Icon(Icons.star_outline_rounded),
                  label: const Text('Calificar al abogado'),
                ),
            ],
          ),
        );
      },
    ),
  );

  Future<void> _finalizeCase(
    BackendCaseDetail detail, {
    bool soloCalificar = false,
  }) async {
    final commentController = TextEditingController();
    var rating = 5;
    final result = await showDialog<(int, String)>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            soloCalificar
                ? 'Calificar al abogado'
                : 'Calificar y finalizar caso',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: rating,
                decoration: const InputDecoration(labelText: 'Calificación'),
                items: [
                  for (var value = 5; value >= 1; value--)
                    DropdownMenuItem(
                      value: value,
                      child: Text(
                        '$value ${value == 1 ? 'estrella' : 'estrellas'}',
                      ),
                    ),
                ],
                onChanged: (value) =>
                    setDialogState(() => rating = value ?? rating),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: commentController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Comentario (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, (
                rating,
                commentController.text.trim(),
              )),
              child: const Text('Enviar reseña'),
            ),
          ],
        ),
      ),
    );
    // El diálogo sigue animando su cierre con este controlador: se libera
    // después del siguiente cuadro para no usarlo ya liberado.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => commentController.dispose(),
    );
    if (result == null || !mounted) return;

    try {
      await context.read<BackendRepository>().finalizeCase(
        caseId: detail.idCaso,
        lawyerId: detail.idAbogado,
        rating: result.$1,
        comment: result.$2,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            soloCalificar
                ? 'Gracias, tu reseña se envió.'
                : 'Caso finalizado y reseña enviada.',
          ),
          backgroundColor: AppColors.emerald,
        ),
      );
      _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ApiService.parseError(error)),
          backgroundColor: AppColors.red,
        ),
      );
    }
  }

  /// Pide al backend un enlace temporal y abre el documento (o lo descarga)
  /// en el navegador o la app del sistema.
  Future<void> _openDocument(
    BackendDocument document, {
    required bool download,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final repository = context.read<BackendRepository>();
    try {
      final links = await repository.getDocumentUrl(
        document.idCaso,
        document.idDocumento,
      );
      final link = download ? links.urlDescarga : links.url;
      final opened =
          link.isNotEmpty &&
          await launchUrl(
            Uri.parse(link),
            mode: LaunchMode.externalApplication,
          );
      if (!opened) {
        messenger.showSnackBar(
          const SnackBar(content: Text('No se pudo abrir el documento.')),
        );
      }
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(ApiService.parseError(error)),
          backgroundColor: AppColors.red,
        ),
      );
    }
  }

  static String _formatDate(DateTime value) {
    final date = value.toLocal();
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  static IconData _eventIcon(String type) => switch (type.toLowerCase()) {
    'mensaje' => Icons.chat_bubble_outline,
    'cita' => Icons.event_outlined,
    'documento' => Icons.description_outlined,
    'factura' => Icons.receipt_long_outlined,
    _ => Icons.history,
  };
}

class _CaseDetailData {
  const _CaseDetailData(this.detail, this.timeline, this.documents);

  final BackendCaseDetail detail;
  final BackendTimeline timeline;
  final List<BackendDocument> documents;
}
