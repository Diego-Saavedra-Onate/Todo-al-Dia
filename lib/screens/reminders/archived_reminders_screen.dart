import 'package:flutter/material.dart';
import 'package:atiempo/core/theme/app_colors.dart';
import 'package:atiempo/models/reminder_model.dart';
import 'package:atiempo/screens/reminders/add_reminder_screen.dart';
import 'package:atiempo/services/firestore_service.dart';
import 'package:atiempo/widgets/reminder_card.dart';

class ArchivedRemindersScreen extends StatefulWidget {
  final String userId;

  const ArchivedRemindersScreen({super.key, required this.userId});

  @override
  State<ArchivedRemindersScreen> createState() =>
      _ArchivedRemindersScreenState();
}

class _ArchivedRemindersScreenState extends State<ArchivedRemindersScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  ReminderCategory? _selectedFilter;

  Future<void> _confirmDelete(ReminderModel reminder) async {
    final palette = AppColors.palette;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar del archivo'),
        content: Text(
          '¿Seguro que deseas eliminar definitivamente "${reminder.titulo}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: palette.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await _firestoreService.deleteReminder(reminder.id);
    }
  }

  Future<void> _unarchiveReminder(ReminderModel reminder) async {
    await _firestoreService.setReminderArchived(reminder, false);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${reminder.titulo}" restaurado a Puntuales.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppColors.palette;
    final archiveCutoff = DateTime.now().subtract(const Duration(days: 15));
    final accentColor = isDark ? palette.darkPrimary : palette.primary;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        title: const Text(
          'Recordatorios Archivados',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: isDark ? palette.darkGradient : palette.lightGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return DropdownMenu<ReminderCategory?>(
                      width: constraints.maxWidth,
                      initialSelection: _selectedFilter,
                      leadingIcon: Icon(
                        Icons.filter_list_rounded,
                        color: accentColor,
                      ),
                      textStyle: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                      inputDecorationTheme: InputDecorationTheme(
                        filled: true,
                        fillColor: isDark ? AppColors.darkCard : Colors.white,
                        floatingLabelBehavior: FloatingLabelBehavior.never,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      menuStyle: MenuStyle(
                        backgroundColor: WidgetStatePropertyAll(
                          isDark ? AppColors.darkCard : Colors.white,
                        ),
                        elevation: const WidgetStatePropertyAll(6),
                        shape: WidgetStatePropertyAll(
                          RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                      dropdownMenuEntries: [
                        const DropdownMenuEntry<ReminderCategory?>(
                          value: null,
                          label: 'Filtrar: Todas las categorías',
                        ),
                        ...ReminderCategory.values.map(
                          (cat) => DropdownMenuEntry<ReminderCategory?>(
                            value: cat,
                            label: 'Filtrar: ${cat.label}',
                          ),
                        ),
                      ],
                      onSelected: (val) =>
                          setState(() => _selectedFilter = val),
                    );
                  },
                ),
              ),
              Expanded(
                child: StreamBuilder<List<ReminderModel>>(
                  stream: _firestoreService.streamUserReminders(widget.userId),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      );
                    }

                    final all = snapshot.data ?? [];
                    final archived =
                        all
                            .where(
                              (r) =>
                                  r.isArchivedAt(archiveCutoff) &&
                                  (_selectedFilter == null ||
                                      r.categoria == _selectedFilter),
                            )
                            .toList()
                          ..sort((a, b) => b.fechaHora.compareTo(a.fechaHora));

                    if (archived.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.darkCard.withValues(alpha: 0.95)
                                  : Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.inventory_2_outlined,
                                  size: 60,
                                  color: isDark
                                      ? palette.darkPrimary
                                      : palette.secondary,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Sin recordatorios archivados',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: accentColor,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Aquí aparecerán los recordatorios que archives manualmente o automáticamente a los 15 días de su fecha.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isDark
                                        ? const Color(0xFF94A3B8)
                                        : const Color(0xFF475569),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      itemCount: archived.length,
                      itemBuilder: (context, index) {
                        final item = archived[index];
                        return ReminderCard(
                          reminder: item,
                          isArchivedView: true,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AddReminderScreen(reminderToEdit: item),
                            ),
                          ),
                          onArchiveToggle: () => _unarchiveReminder(item),
                          onDelete: () => _confirmDelete(item),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
