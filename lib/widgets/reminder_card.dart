import 'package:flutter/material.dart';
import 'package:atiempo/models/reminder_model.dart';
import 'package:atiempo/core/theme/app_colors.dart';

class ReminderCard extends StatelessWidget {
  final ReminderModel reminder;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback? onToggleAlarm;

  const ReminderCard({
    super.key,
    required this.reminder,
    required this.onTap,
    required this.onDelete,
    this.onToggleAlarm,
  });

  Color _categoryColor() {
    if (reminder.esDiario) return AppColors.tealGreen;
    switch (reminder.categoria) {
      case ReminderCategory.citaMedica:
        return AppColors.emeraldGreen;
      case ReminderCategory.pago:
        return AppColors.skyBlue;
      case ReminderCategory.evento:
        return AppColors.primaryBlue;
    }
  }

  IconData _categoryIcon() {
    if (reminder.esDiario) return Icons.repeat_rounded;
    switch (reminder.categoria) {
      case ReminderCategory.citaMedica:
        return Icons.medical_services_rounded;
      case ReminderCategory.pago:
        return Icons.payments_rounded;
      case ReminderCategory.evento:
        return Icons.event_rounded;
    }
  }

  String _formatDateTime(DateTime dt) {
    final hour = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    if (reminder.esDiario) {
      return 'Todos los días • $hour:$min hrs';
    }
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    return '$day/$month/${dt.year} • $hour:$min hrs';
  }

  @override
  Widget build(BuildContext context) {
    final color = _categoryColor();
    final bool isAutoCompleted =
        !reminder.esDiario && reminder.fechaHora.isBefore(DateTime.now());

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: isAutoCompleted ? 0 : 2,
      color: isAutoCompleted ? AppColors.softMintBg : Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isAutoCompleted
              ? AppColors.lightSky
              : color.withValues(alpha: 0.35),
          width: 1.3,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: isAutoCompleted ? 0.08 : 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isAutoCompleted
                      ? Icons.check_circle_rounded
                      : _categoryIcon(),
                  color: isAutoCompleted ? AppColors.royalBlue : color,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reminder.titulo,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        decoration: isAutoCompleted
                            ? TextDecoration.lineThrough
                            : null,
                        color: isAutoCompleted
                            ? const Color(0xFF64748B)
                            : const Color(0xFF0F172A),
                      ),
                    ),
                    if (reminder.descripcion.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        reminder.descripcion,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          decoration: isAutoCompleted
                              ? TextDecoration.lineThrough
                              : null,
                          color: isAutoCompleted
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF475569),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          reminder.esDiario
                              ? Icons.alarm_rounded
                              : Icons.schedule_rounded,
                          size: 15,
                          color: isAutoCompleted
                              ? const Color(0xFF64748B)
                              : color,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            isAutoCompleted
                                ? '${_formatDateTime(reminder.fechaHora)} (Pasado)'
                                : _formatDateTime(reminder.fechaHora),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: isAutoCompleted
                                  ? const Color(0xFF64748B)
                                  : color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (!isAutoCompleted && onToggleAlarm != null)
                IconButton(
                  tooltip: reminder.esInsistente
                      ? 'Desactivar alarma insistente'
                      : 'Activar alarma insistente',
                  icon: Icon(
                    reminder.esInsistente
                        ? Icons.alarm_on_rounded
                        : Icons.alarm_off_rounded,
                    color: reminder.esInsistente
                        ? AppColors.emeraldGreen
                        : const Color(0xFF94A3B8),
                  ),
                  onPressed: onToggleAlarm,
                ),
              IconButton(
                tooltip: 'Eliminar',
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.royalBlue,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
