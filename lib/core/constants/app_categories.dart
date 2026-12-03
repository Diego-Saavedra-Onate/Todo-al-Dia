import 'package:flutter/material.dart';
import 'package:atiempo/models/reminder_model.dart';

class CategoryConfig {
  final String label;
  final IconData icon;
  final Color color;

  const CategoryConfig({
    required this.label,
    required this.icon,
    required this.color,
  });
}

const Map<ReminderCategory, CategoryConfig> appCategories = {
  ReminderCategory.medica: CategoryConfig(
    label: 'Hora Médica',
    icon: Icons.medical_services_rounded,
    color: Color(0xFF0D9488),
  ),
  ReminderCategory.pago: CategoryConfig(
    label: 'Pago / Cuenta',
    icon: Icons.payments_rounded,
    color: Color(0xFFD97706),
  ),
  ReminderCategory.evento: CategoryConfig(
    label: 'Evento / Trámite',
    icon: Icons.event_available_rounded,
    color: Color(0xFF2563EB),
  ),
  ReminderCategory.otro: CategoryConfig(
    label: 'Otro Recordatorio',
    icon: Icons.notifications_active_rounded,
    color: Color(0xFF7C3AED),
  ),
};
