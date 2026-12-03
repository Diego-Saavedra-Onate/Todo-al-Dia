import 'package:flutter/material.dart';
import 'package:atiempo/models/reminder_model.dart';
import 'package:atiempo/services/auth_service.dart';
import 'package:atiempo/services/firestore_service.dart';

class AddReminderScreen extends StatefulWidget {
  const AddReminderScreen({super.key});

  @override
  State<AddReminderScreen> createState() => _AddReminderScreenState();
}

class _AddReminderScreenState extends State<AddReminderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _tituloController = TextEditingController();
  final _descripcionController = TextEditingController();

  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();

  ReminderCategory _selectedCategory = ReminderCategory.citaMedica;
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 10, minute: 0);
  int _minutosAnticipacion = 60;
  bool _isSaving = false;

  static const List<int> _minutosOpciones = [0, 15, 30, 60, 120, 1440];

  String _labelAnticipacion(int min) {
    switch (min) {
      case 0:
        return 'A la hora exacta';
      case 15:
        return '15 minutos antes';
      case 30:
        return '30 minutos antes';
      case 60:
        return '1 hora antes';
      case 120:
        return '2 horas antes';
      case 1440:
        return '1 día antes (24 h)';
      default:
        return '$min minutos antes';
    }
  }

  String _formatDate(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    return '$day/$month/${d.year}';
  }

  String _formatTime(TimeOfDay t) {
    final hour = t.hour.toString().padLeft(2, '0');
    final min = t.minute.toString().padLeft(2, '0');
    return '$hour:$min hrs';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(today) ? today : _selectedDate,
      firstDate: today,
      lastDate: DateTime(now.year + 3, now.month, now.day),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _saveReminder() async {
    if (!_formKey.currentState!.validate()) return;
    final user = _authService.currentUser;
    if (user == null) return;

    setState(() => _isSaving = true);
    try {
      final fechaHoraFinal = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      if (fechaHoraFinal.isBefore(DateTime.now())) {
        setState(() => _isSaving = false);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Elige una fecha y hora futura.'),
            backgroundColor: Colors.orange.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      final newReminder = ReminderModel(
        id: '',
        userId: user.uid,
        titulo: _tituloController.text.trim(),
        descripcion: _descripcionController.text.trim(),
        categoria: _selectedCategory,
        fechaHora: fechaHoraFinal,
        minutosAnticipacion: _minutosAnticipacion,
        completado: false,
      );

      await _firestoreService.createReminder(newReminder);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Recordatorio guardado correctamente.'),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar: $e'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _tituloController.dispose();
    _descripcionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nuevo Recordatorio')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '¿Qué necesitas recordar?',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              SegmentedButton<ReminderCategory>(
                segments: const [
                  ButtonSegment(
                    value: ReminderCategory.citaMedica,
                    label: Text('Cita'),
                    icon: Icon(Icons.medical_services_outlined),
                  ),
                  ButtonSegment(
                    value: ReminderCategory.pago,
                    label: Text('Pago'),
                    icon: Icon(Icons.payments_outlined),
                  ),
                  ButtonSegment(
                    value: ReminderCategory.evento,
                    label: Text('Evento'),
                    icon: Icon(Icons.event_outlined),
                  ),
                ],
                selected: {_selectedCategory},
                onSelectionChanged: (set) {
                  setState(() => _selectedCategory = set.first);
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _tituloController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: _selectedCategory == ReminderCategory.citaMedica
                      ? 'Ej: Control médico / Dentista'
                      : _selectedCategory == ReminderCategory.pago
                      ? 'Ej: Cuenta de la luz / Agua'
                      : 'Ej: Reunión / Cumpleaños',
                  prefixIcon: const Icon(Icons.title_rounded),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Escribe un título para identificarlo'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descripcionController,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Notas adicionales (lugar, monto, doctor...)',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Fecha y Hora',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_rounded),
                      label: Text(_formatDate(_selectedDate)),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.access_time_rounded),
                      label: Text(_formatTime(_selectedTime)),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                '¿Cuándo quieres que te avise?',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: _minutosAnticipacion,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.notifications_active_outlined),
                ),
                items: _minutosOpciones
                    .map(
                      (min) => DropdownMenuItem<int>(
                        value: min,
                        child: Text(_labelAnticipacion(min)),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _minutosAnticipacion = val);
                  }
                },
              ),
              const SizedBox(height: 28),
              ElevatedButton.icon(
                onPressed: _isSaving ? null : _saveReminder,
                icon: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Icon(Icons.check_circle_outline_rounded),
                label: Text(
                  _isSaving ? 'Guardando...' : 'Guardar Recordatorio',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1D4ED8),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
