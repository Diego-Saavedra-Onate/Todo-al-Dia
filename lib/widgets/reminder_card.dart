import 'package:flutter/material.dart';
import 'package:atiempo/models/reminder_model.dart';

class ReminderCard extends StatelessWidget {
  final ReminderModel reminder;
  final ValueChanged<bool> onToggleCompleted;
  final VoidCallback onDelete;

  const ReminderCard({
    super.key,
    required this.reminder,
    required this.onToggleCompleted,
    required this.onDelete,
  });

  Color _categoryColor() {
    switch (reminder.categoria) {
      case ReminderCategory.citaMedica:
        return const Color(0xFF0D9488); // Verde azulado médico
      case ReminderCategory.pago:
        return const Color(0xFFD97706); // Ámbar pagos
      case ReminderCategory.evento:
        return const Color(0xFF2563EB); // Azul eventos
    }
  }

  IconData _categoryIcon() {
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
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final hour = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$day/$month/${dt.year} • $hour:$min hrs';
  }

  @override
  Widget build(BuildContext context) {
    final color = _categoryColor();
    final isPast =
        !reminder.completado && reminder.fechaHora.isBefore(DateTime.now());

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: reminder.completado ? 0 : 2,
      color: reminder.completado ? const Color(0xFFF1F5F9) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isPast
              ? Colors.red.shade300
              : (reminder.completado
                    ? const Color(0xFFCBD5E1)
                    : color.withValues(alpha: 0.3)),
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Checkbox(
              value: reminder.completado,
              activeColor: color,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
              onChanged: (val) => onToggleCompleted(val ?? false),
            ),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(_categoryIcon(), color: color, size: 26),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    reminder.titulo,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      decoration: reminder.completado
                          ? TextDecoration.lineThrough
                          : null,
                      color: reminder.completado
                          ? const Color(0xFF64748B)
                          : const Color(0xFF0F172A),
                    ),
                  ),
                  if (reminder.descripcion.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      reminder.descripcion,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 15,
                        color: isPast ? Colors.red.shade700 : color,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _formatDateTime(reminder.fechaHora),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: isPast ? Colors.red.shade700 : color,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Eliminar',
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.grey,
              ),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
