import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_colors.dart';
import '../models/backend_models.dart';
import '../services/api_service.dart';
import '../services/backend_repository.dart';

class AppointmentScreen extends StatefulWidget {
  const AppointmentScreen({super.key});

  @override
  State<AppointmentScreen> createState() => _AppointmentScreenState();
}

class _AppointmentScreenState extends State<AppointmentScreen> {
  late Future<List<BackendCase>> _casesFuture;
  int? _initialCaseId;
  int? _selectedCaseId;
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  String _modality = 'virtual';
  bool _loading = false;
  bool _routeRead = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_routeRead) return;
    _routeRead = true;
    final arguments = ModalRoute.of(context)?.settings.arguments;
    if (arguments is int) {
      _initialCaseId = arguments;
    } else if (arguments is Map) {
      _initialCaseId = int.tryParse(
        (arguments['caseId'] ?? arguments['idCaso'])?.toString() ?? '',
      );
    }
    _casesFuture = context.read<BackendRepository>().getCases();
  }

  Future<void> _schedule() async {
    final caseId = _selectedCaseId;
    final repository = context.read<BackendRepository>();
    if (caseId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona el caso para la cita.')),
      );
      return;
    }

    final dateTime = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _time.hour,
      _time.minute,
    );
    if (!dateTime.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La cita debe ser en el futuro.')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final selectedCase = (await _casesFuture).where(
        (item) => item.idCaso == caseId,
      );
      if (selectedCase.isEmpty) {
        throw StateError('El caso seleccionado ya no está disponible.');
      }
      final appointment = await repository.scheduleAppointment(
        caseId: caseId,
        lawyerId: selectedCase.first.idAbogado,
        dateTime: dateTime,
        modality: _modality,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cita agendada correctamente.'),
          backgroundColor: AppColors.emerald,
        ),
      );
      Navigator.pop(context, appointment);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ApiService.parseError(error)),
          backgroundColor: AppColors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Agendar consulta')),
    body: FutureBuilder<List<BackendCase>>(
      future: _casesFuture,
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
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => setState(() {
                      _casesFuture = context
                          .read<BackendRepository>()
                          .getCases();
                    }),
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
        final cases = snapshot.data!
            .where(
              (item) =>
                  item.estadoCaso != 'cerrado' &&
                  item.estadoCaso != 'cancelado',
            )
            .toList();
        _selectedCaseId ??=
            cases
                .where((item) => item.idCaso == _initialCaseId)
                .firstOrNull
                ?.idCaso ??
            cases.firstOrNull?.idCaso;
        if (cases.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No hay casos activos disponibles para agendar una cita.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            DropdownButtonFormField<int>(
              initialValue: _selectedCaseId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Caso'),
              items: [
                for (final item in cases)
                  DropdownMenuItem(
                    value: item.idCaso,
                    child: Text(
                      'Caso #${item.idCaso} · ${item.titulo}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => _selectedCaseId = value),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _modality,
              decoration: const InputDecoration(labelText: 'Modalidad'),
              items: const [
                DropdownMenuItem(value: 'virtual', child: Text('Virtual')),
                DropdownMenuItem(
                  value: 'presencial',
                  child: Text('Presencial'),
                ),
              ],
              onChanged: (value) =>
                  setState(() => _modality = value ?? _modality),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('Fecha'),
              subtitle: Text(_formatDate(_date)),
              onTap: _pickDate,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: const Text('Hora'),
              subtitle: Text(_time.format(context)),
              onTap: _pickTime,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _loading ? null : _schedule,
              child: _loading
                  ? const CircularProgressIndicator()
                  : const Text('Confirmar cita'),
            ),
          ],
        );
      },
    ),
  );

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(DateTime.now()) ? DateTime.now() : _date,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (selected == null || !mounted) return;
    setState(() => _date = selected);
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(context: context, initialTime: _time);
    if (selected == null || !mounted) return;
    setState(() => _time = selected);
  }

  static String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}
