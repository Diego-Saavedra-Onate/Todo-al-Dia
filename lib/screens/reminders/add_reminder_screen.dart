import 'package:flutter/material.dart';
import 'package:atiempo/core/theme/app_colors.dart';
import 'package:atiempo/models/reminder_model.dart';
import 'package:atiempo/services/auth_service.dart';
import 'package:atiempo/services/firestore_service.dart';

class AddReminderScreen extends StatefulWidget {
  final bool initialIsDaily;
  final ReminderModel? reminderToEdit;

  const AddReminderScreen({
    super.key,
    this.initialIsDaily = false,
    this.reminderToEdit,
  });

  @override
  State<AddReminderScreen> createState() => _AddReminderScreenState();
}

class _AddReminderScreenState extends State<AddReminderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _tituloController = TextEditingController();
  final _descripcionController = TextEditingController();

  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();

  late bool _esDiario;
  late bool _esInsistente;
  ReminderCategory _selectedCategory = ReminderCategory.citaMedica;
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 10, minute: 0);
  int _minutosAnticipacion = 0;
  bool _isSaving = false;

  static const List<int> _minutosOpciones = [0, 15, 30, 60, 120, 1440];

  bool get _isEditing => widget.reminderToEdit != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.reminderToEdit;
    if (existing != null) {
      _esDiario = existing.esDiario;
      _esInsistente = existing.esInsistente;
      _selectedCategory = existing.categoria;
      _tituloController.text = existing.titulo;
      _descripcionController.text = existing.descripcion;
      _selectedDate = existing.fechaHora;
      _selectedTime = TimeOfDay(
        hour: existing.fechaHora.hour,
        minute: existing.fechaHora.minute,
      );
      _minutosAnticipacion = existing.minutosAnticipacion;
    } else {
      _esDiario = widget.initialIsDaily;
      _minutosAnticipacion = _esDiario ? 0 : 60;
      _esInsistente =
          _esDiario || _selectedCategory == ReminderCategory.citaMedica;
    }
  }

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

  void _applyQuickDateTime(DateTime target) {
    setState(() {
      _selectedDate = DateTime(target.year, target.month, target.day);
      _selectedTime = TimeOfDay(hour: target.hour, minute: target.minute);
    });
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

    final palette = AppColors.palette;

    setState(() => _isSaving = true);
    try {
      final now = DateTime.now();
      final fechaHoraFinal = _esDiario
          ? DateTime(
              now.year,
              now.month,
              now.day,
              _selectedTime.hour,
              _selectedTime.minute,
            )
          : DateTime(
              _selectedDate.year,
              _selectedDate.month,
              _selectedDate.day,
              _selectedTime.hour,
              _selectedTime.minute,
            );

      if (!_esDiario && fechaHoraFinal.isBefore(now)) {
        setState(() => _isSaving = false);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Elige una fecha y hora futura.'),
            backgroundColor: palette.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      if (_isEditing) {
        final updatedReminder = ReminderModel(
          id: widget.reminderToEdit!.id,
          userId: user.uid,
          titulo: _tituloController.text.trim(),
          descripcion: _descripcionController.text.trim(),
          categoria: _selectedCategory,
          fechaHora: fechaHoraFinal,
          minutosAnticipacion: _minutosAnticipacion,
          completado: false,
          esDiario: _esDiario,
          esInsistente: _esInsistente,
        );
        await _firestoreService.updateReminder(updatedReminder);
      } else {
        final newReminder = ReminderModel(
          id: '',
          userId: user.uid,
          titulo: _tituloController.text.trim(),
          descripcion: _descripcionController.text.trim(),
          categoria: _selectedCategory,
          fechaHora: fechaHoraFinal,
          minutosAnticipacion: _minutosAnticipacion,
          completado: false,
          esDiario: _esDiario,
          esInsistente: _esInsistente,
        );
        await _firestoreService.createReminder(newReminder);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Cambios guardados y alarma actualizada.'
                : (_esDiario
                      ? 'Rutina diaria guardada correctamente.'
                      : 'Recordatorio guardado correctamente.'),
          ),
          backgroundColor: palette.accent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar: $e'),
          backgroundColor: palette.primary,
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
    final validOptions = _esDiario ? [0, 15, 30] : _minutosOpciones;
    final currentAnticipacion = validOptions.contains(_minutosAnticipacion)
        ? _minutosAnticipacion
        : validOptions.first;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppColors.palette;
    final cardBg = isDark ? AppColors.darkCard : Colors.white;
    final fieldBg = isDark ? AppColors.darkSurface : palette.softBg;
    final sectionTitleColor = isDark ? Colors.white : palette.primary;
    final iconAccent = isDark ? palette.darkPrimary : palette.secondary;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        title: Text(
          _isEditing
              ? (_esDiario ? 'Editar Rutina Diaria' : 'Editar Recordatorio')
              : (_esDiario ? 'Nueva Rutina Diaria' : 'Nuevo Recordatorio'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: isDark ? palette.darkGradient : palette.lightGradient,
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Card(
              color: cardBg,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Tipo de recordatorio',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                          color: sectionTitleColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(
                            value: false,
                            label: Text('Puntual (Fecha)'),
                            icon: Icon(Icons.event_note_rounded),
                          ),
                          ButtonSegment(
                            value: true,
                            label: Text('Diario (Todos los días)'),
                            icon: Icon(Icons.repeat_rounded),
                          ),
                        ],
                        selected: {_esDiario},
                        onSelectionChanged: (set) {
                          setState(() {
                            _esDiario = set.first;
                            _minutosAnticipacion = _esDiario ? 0 : 60;
                            _esInsistente =
                                _esDiario ||
                                _selectedCategory ==
                                    ReminderCategory.citaMedica;
                          });
                        },
                      ),
                      const SizedBox(height: 18),

                      if (!_esDiario) ...[
                        Text(
                          'Categoría',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                            color: sectionTitleColor,
                          ),
                        ),
                        const SizedBox(height: 10),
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
                            setState(() {
                              _selectedCategory = set.first;
                              _esInsistente =
                                  _selectedCategory ==
                                  ReminderCategory.citaMedica;
                            });
                          },
                        ),
                        const SizedBox(height: 18),
                      ],

                      TextFormField(
                        controller: _tituloController,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: fieldBg,
                          labelText: _esDiario
                              ? 'Ej: Tomar Agua / Ducha Previa / etc'
                              : _selectedCategory == ReminderCategory.citaMedica
                              ? 'Ej: Dentista / Médico / Psicóloga'
                              : _selectedCategory == ReminderCategory.pago
                              ? 'Ej: Cuentas / Membresías / Deudas'
                              : 'Ej: Reunión / Cumpleaños',
                          prefixIcon: Icon(
                            Icons.title_rounded,
                            color: iconAccent,
                          ),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Escribe un título para identificarlo'
                            : null,
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _descripcionController,
                        maxLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: fieldBg,
                          labelText: _esDiario
                              ? 'Indicaciones (Remedios, Estudios, Etc)'
                              : 'Notas adicionales (lugar, monto, doctor...)',
                          prefixIcon: Icon(
                            Icons.notes_rounded,
                            color: iconAccent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      Text(
                        _esDiario ? 'Hora diaria del aviso' : 'Fecha y Hora',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                          color: sectionTitleColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (!_esDiario) ...[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickDate,
                                icon: Icon(
                                  Icons.calendar_today_rounded,
                                  color: iconAccent,
                                ),
                                label: Text(_formatDate(_selectedDate)),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: fieldBg,
                                  foregroundColor: sectionTitleColor,
                                  minimumSize: const Size(0, 50),
                                  side: BorderSide(
                                    color: palette.secondary.withValues(
                                      alpha: 0.45,
                                    ),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _pickTime,
                              icon: Icon(
                                Icons.access_time_rounded,
                                color: iconAccent,
                              ),
                              label: Text(_formatTime(_selectedTime)),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: fieldBg,
                                foregroundColor: sectionTitleColor,
                                minimumSize: const Size(0, 50),
                                side: BorderSide(
                                  color: palette.secondary.withValues(
                                    alpha: 0.45,
                                  ),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (!_esDiario) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            ActionChip(
                              avatar: Icon(
                                Icons.bolt_rounded,
                                size: 16,
                                color: palette.accent,
                              ),
                              label: const Text(
                                'En 30 min',
                                style: TextStyle(fontSize: 12.5),
                              ),
                              backgroundColor: fieldBg,
                              onPressed: () {
                                _applyQuickDateTime(
                                  DateTime.now().add(
                                    const Duration(minutes: 30),
                                  ),
                                );
                                setState(() => _minutosAnticipacion = 0);
                              },
                            ),
                            ActionChip(
                              avatar: Icon(
                                Icons.schedule_rounded,
                                size: 16,
                                color: iconAccent,
                              ),
                              label: const Text(
                                'En 1 hora',
                                style: TextStyle(fontSize: 12.5),
                              ),
                              backgroundColor: fieldBg,
                              onPressed: () {
                                _applyQuickDateTime(
                                  DateTime.now().add(const Duration(hours: 1)),
                                );
                                setState(() => _minutosAnticipacion = 0);
                              },
                            ),
                            ActionChip(
                              avatar: Icon(
                                Icons.wb_sunny_outlined,
                                size: 16,
                                color: iconAccent,
                              ),
                              label: const Text(
                                'Mañana 09:00',
                                style: TextStyle(fontSize: 12.5),
                              ),
                              backgroundColor: fieldBg,
                              onPressed: () {
                                final tomorrow = DateTime.now().add(
                                  const Duration(days: 1),
                                );
                                _applyQuickDateTime(
                                  DateTime(
                                    tomorrow.year,
                                    tomorrow.month,
                                    tomorrow.day,
                                    9,
                                    0,
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),

                      Text(
                        '¿Cuándo quieres que te avise?',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                          color: sectionTitleColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        initialValue: currentAnticipacion,
                        dropdownColor: cardBg,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: fieldBg,
                          prefixIcon: Icon(
                            Icons.notifications_active_outlined,
                            color: iconAccent,
                          ),
                        ),
                        items: validOptions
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
                      const SizedBox(height: 16),

                      Container(
                        decoration: BoxDecoration(
                          color: fieldBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _esInsistente
                                ? palette.accent
                                : (isDark
                                      ? const Color(0xFF334155)
                                      : Colors.grey.shade300),
                            width: _esInsistente ? 1.4 : 1,
                          ),
                        ),
                        child: SwitchListTile(
                          value: _esInsistente,
                          activeThumbColor: palette.accent,
                          secondary: Icon(
                            Icons.alarm_on_rounded,
                            color: _esInsistente ? palette.accent : iconAccent,
                          ),
                          title: Text(
                            'Alarma insistente (Importante)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: sectionTitleColor,
                            ),
                          ),
                          subtitle: Text(
                            'Suena máximo 20s por aviso al 1, 5, 10 y 15 min hasta marcarlo como listo.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isDark ? const Color(0xFF94A3B8) : null,
                            ),
                          ),
                          onChanged: (val) =>
                              setState(() => _esInsistente = val),
                        ),
                      ),
                      const SizedBox(height: 22),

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
                          _isSaving
                              ? 'Guardando...'
                              : (_isEditing
                                    ? 'Guardar Cambios'
                                    : (_esDiario
                                          ? 'Guardar Rutina Diaria'
                                          : 'Guardar Recordatorio')),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
