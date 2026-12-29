import 'package:flutter/material.dart';
import 'package:atiempo/models/reminder_model.dart';
import 'package:atiempo/core/theme/app_colors.dart';

class ReminderCard extends StatelessWidget {
  final ReminderModel reminder;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback? onToggleAlarm;
  final VoidCallback? onToggleComplete;
  final VoidCallback? onArchiveToggle;
  final bool isArchivedView;

  const ReminderCard({
    super.key,
    required this.reminder,
    required this.onTap,
    required this.onDelete,
    this.onToggleAlarm,
    this.onToggleComplete,
    this.onArchiveToggle,
    this.isArchivedView = false,
  });

  Color _categoryColor(bool isDark, AppPalette palette) {
    if (reminder.esDiario) {
      return isDark ? palette.darkPrimary : palette.primary;
    }
    switch (reminder.categoria) {
      case ReminderCategory.citaMedica:
        return palette.accent;
      case ReminderCategory.pago:
        return isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
      case ReminderCategory.evento:
        return isDark ? palette.darkPrimary : palette.secondary;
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppColors.palette;
    final color = _categoryColor(isDark, palette);

    final bool isDone = reminder.esDiario
        ? reminder.ultimaFechaCompletado == ReminderModel.todayKey()
        : (reminder.completado || reminder.fechaHora.isBefore(DateTime.now()));

    final bool showArchiveButton =
        !reminder.esDiario &&
        onArchiveToggle != null &&
        (isDone || isArchivedView);

    final Color cardBg = isDark
        ? (isDone
              ? AppColors.darkBg.withValues(alpha: 0.75)
              : AppColors.darkCard)
        : (isDone ? palette.softBg : Colors.white);

    final Color titleColor = isDark
        ? (isDone ? const Color(0xFF64748B) : Colors.white)
        : (isDone ? const Color(0xFF64748B) : const Color(0xFF0F172A));

    final Color descColor = isDark
        ? (isDone ? const Color(0xFF475569) : const Color(0xFF94A3B8))
        : (isDone ? const Color(0xFF94A3B8) : const Color(0xFF475569));

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: isDone ? 0 : 2,
      color: cardBg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isDone
              ? (isDark ? const Color(0xFF1E293B) : palette.softTint)
              : color.withValues(alpha: 0.35),
          width: 1.3,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Franja lateral de categoría
              Container(
                width: 5,
                color: isDone ? color.withValues(alpha: 0.3) : color,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
                  child: Row(
                    children: [
                      // Ícono de categoría o botón táctil de completar
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: onToggleComplete,
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isDone
                                ? palette.accent.withValues(alpha: 0.16)
                                : color.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            isDone
                                ? Icons.check_circle_rounded
                                : _categoryIcon(),
                            color: isDone ? palette.accent : color,
                            size: 25,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              reminder.titulo,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.bold,
                                decoration: isDone
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: titleColor,
                              ),
                            ),
                            if (reminder.descripcion.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                reminder.descripcion,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  decoration: isDone
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: descColor,
                                ),
                              ),
                            ],
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                Icon(
                                  reminder.esDiario
                                      ? Icons.schedule_rounded
                                      : Icons.event_available_rounded,
                                  size: 14,
                                  color: isDone
                                      ? const Color(0xFF64748B)
                                      : color,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    isDone
                                        ? '${_formatDateTime(reminder.fechaHora)} • Listo'
                                        : _formatDateTime(reminder.fechaHora),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: isDone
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
                      if (onToggleComplete != null)
                        IconButton(
                          tooltip: isDone
                              ? 'Marcar como pendiente'
                              : 'Marcar como listo',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            isDone
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            color: isDone
                                ? palette.accent
                                : const Color(0xFF94A3B8),
                          ),
                          onPressed: onToggleComplete,
                        ),
                      if (!isDone && onToggleAlarm != null)
                        IconButton(
                          tooltip: reminder.esInsistente
                              ? 'Desactivar alarma insistente'
                              : 'Activar alarma insistente',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            reminder.esInsistente
                                ? Icons.alarm_on_rounded
                                : Icons.alarm_off_rounded,
                            color: reminder.esInsistente
                                ? palette.accent
                                : const Color(0xFF94A3B8),
                          ),
                          onPressed: onToggleAlarm,
                        ),
                      if (showArchiveButton)
                        IconButton(
                          tooltip: isArchivedView
                              ? 'Sacar de archivados'
                              : 'Archivar',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            isArchivedView
                                ? Icons.unarchive_outlined
                                : Icons.archive_outlined,
                            color: isDark
                                ? palette.darkPrimary
                                : palette.secondary,
                          ),
                          onPressed: onArchiveToggle,
                        ),
                      IconButton(
                        tooltip: 'Eliminar',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: isDark ? palette.darkPrimary : palette.primary,
                        ),
                        onPressed: onDelete,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
