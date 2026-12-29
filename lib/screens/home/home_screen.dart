import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:atiempo/core/theme/app_colors.dart';
import 'package:atiempo/models/reminder_model.dart';
import 'package:atiempo/models/user_model.dart';
import 'package:atiempo/screens/profile/profile_settings_screen.dart';
import 'package:atiempo/screens/reminders/add_reminder_screen.dart';
import 'package:atiempo/screens/reminders/archived_reminders_screen.dart';
import 'package:atiempo/services/auth_service.dart';
import 'package:atiempo/services/firestore_service.dart';
import 'package:atiempo/services/notification_service.dart';
import 'package:atiempo/widgets/reminder_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();

  bool _showDailyTab = true;
  ReminderCategory? _selectedFilter;

  final Map<String, String> _syncedSignatures = {};

  String _formatTodayHeader() {
    const weekdays = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    const months = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    final now = DateTime.now();
    return '${weekdays[now.weekday - 1]}, ${now.day} de ${months[now.month - 1]}';
  }

  void _syncLocalNotifications(List<ReminderModel> reminders) {
    final activeIds = <String>{};

    for (final r in reminders) {
      if (r.id.isEmpty) continue;
      activeIds.add(r.id);

      final signature =
          '${r.titulo}|${r.descripcion}|${r.fechaHora.millisecondsSinceEpoch}|${r.esDiario}|${r.esInsistente}|${r.minutosAnticipacion}|${r.completado}|${r.archivado}';

      if (_syncedSignatures[r.id] != signature) {
        _syncedSignatures[r.id] = signature;
        if (!r.esDiario && (r.completado || r.archivado)) {
          NotificationService().cancelReminderNotification(r.id);
        } else {
          NotificationService().scheduleReminderNotification(r);
        }
      }
    }

    final removedIds = _syncedSignatures.keys
        .where((id) => !activeIds.contains(id))
        .toList();
    for (final id in removedIds) {
      _syncedSignatures.remove(id);
      NotificationService().cancelReminderNotification(id);
    }
  }

  ({ReminderModel reminder, DateTime nextOccurrence})? _findNextUpcoming(
    List<ReminderModel> allReminders,
  ) {
    final now = DateTime.now();
    final todayStr = ReminderModel.todayKey();
    ({ReminderModel reminder, DateTime nextOccurrence})? closest;

    for (final r in allReminders) {
      DateTime? candidate;

      if (r.esDiario) {
        final doneToday = r.ultimaFechaCompletado == todayStr;
        var todayOcc = DateTime(
          now.year,
          now.month,
          now.day,
          r.fechaHora.hour,
          r.fechaHora.minute,
        );
        if (!todayOcc.isAfter(now) || doneToday) {
          todayOcc = todayOcc.add(const Duration(days: 1));
        }
        candidate = todayOcc;
      } else if (!r.completado && !r.archivado && r.fechaHora.isAfter(now)) {
        candidate = r.fechaHora;
      }

      if (candidate != null) {
        if (closest == null || candidate.isBefore(closest.nextOccurrence)) {
          closest = (reminder: r, nextOccurrence: candidate);
        }
      }
    }
    return closest;
  }

  String _formatCountdown(DateTime target) {
    final diff = target.difference(DateTime.now());
    if (diff.inMinutes < 1) return 'En menos de 1 min';
    if (diff.inMinutes < 60) return 'En ${diff.inMinutes} min';
    if (diff.inHours < 24) {
      final mins = diff.inMinutes % 60;
      return mins > 0
          ? 'En ${diff.inHours} h $mins min'
          : 'En ${diff.inHours} h';
    }
    final days = diff.inDays;
    return days == 1 ? 'Mañana' : 'En $days días';
  }

  String _formatHour(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _toggleComplete(ReminderModel reminder) async {
    final todayStr = ReminderModel.todayKey();
    final docRef = FirebaseFirestore.instance
        .collection('reminders')
        .doc(reminder.id);

    if (reminder.esDiario) {
      final isDoneToday = reminder.ultimaFechaCompletado == todayStr;
      await docRef.update({
        'ultimaFechaCompletado': isDoneToday ? '' : todayStr,
      });
      if (!isDoneToday) {
        await NotificationService().cancelInsistentRepetitions(reminder.id);
      }
    } else {
      final newState = !reminder.completado;
      await docRef.update({'completado': newState});
      if (newState) {
        await NotificationService().cancelReminderNotification(reminder.id);
      } else {
        await NotificationService().scheduleReminderNotification(reminder);
      }
    }
  }

  Future<void> _archiveManually(ReminderModel reminder) async {
    await _firestoreService.setReminderArchived(reminder, true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${reminder.titulo}" movido a Archivados.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildNextUpBanner({
    required ReminderModel reminder,
    required DateTime nextOccurrence,
    required bool isDark,
    required AppPalette palette,
  }) {
    final cardBg = isDark ? AppColors.darkCard : Colors.white;
    final titleColor = isDark ? Colors.white : palette.primary;
    final subtitleColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);
    final highlightColor = reminder.esInsistente
        ? Colors.amber.shade700
        : palette.accent;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Material(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        elevation: 3,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AddReminderScreen(reminderToEdit: reminder),
            ),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: reminder.esInsistente
                    ? Colors.amber.shade600
                    : palette.accent,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color:
                        (reminder.esInsistente ? Colors.amber : palette.accent)
                            .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    reminder.esInsistente
                        ? Icons.alarm_on_rounded
                        : Icons.upcoming_rounded,
                    color: highlightColor,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'PRÓXIMO AVISO',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: highlightColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.darkSurface
                                  : palette.softBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _formatCountdown(nextOccurrence),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: titleColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        reminder.titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: titleColor,
                        ),
                      ),
                      Text(
                        '${_formatHour(nextOccurrence)} hrs • ${reminder.esDiario ? "Rutina diaria" : reminder.categoria.label}',
                        style: TextStyle(fontSize: 12.5, color: subtitleColor),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: subtitleColor),
              ],
            ),
          ),
        ),
      ),
    );
  }

  ImageProvider? _buildAvatarProvider(String? photoUrl) {
    if (photoUrl == null || photoUrl.isEmpty) return null;
    if (photoUrl.startsWith('data:image')) {
      final base64Str = photoUrl.split(',').last;
      return MemoryImage(base64Decode(base64Str));
    }
    return NetworkImage(photoUrl);
  }

  Future<void> _confirmSignOut() async {
    final palette = AppColors.palette;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text(
          '¿Seguro que deseas cerrar tu sesión en TodoAlDia?',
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
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await _authService.signOut();
    }
  }

  Future<void> _toggleAlarm(ReminderModel reminder) async {
    final palette = AppColors.palette;
    final estabaActiva = reminder.esInsistente;
    await _firestoreService.toggleReminderInsistent(reminder);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          estabaActiva
              ? 'Alarma insistente desactivada para "${reminder.titulo}".'
              : 'Alarma insistente activada para "${reminder.titulo}".',
        ),
        backgroundColor: estabaActiva ? palette.primary : palette.accent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmDelete(ReminderModel reminder) async {
    final palette = AppColors.palette;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          reminder.esDiario
              ? 'Eliminar rutina diaria'
              : 'Eliminar recordatorio',
        ),
        content: Text('¿Seguro que deseas eliminar "${reminder.titulo}"?'),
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

  @override
  Widget build(BuildContext context) {
    final User? currentUser = _authService.currentUser;
    if (currentUser == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppColors.palette;
    final activeTabBg = isDark ? AppColors.darkCard : Colors.white;
    final activeTabFg = isDark ? palette.darkPrimary : palette.primary;
    final archiveCutoff = DateTime.now().subtract(const Duration(days: 15));

    return StreamBuilder<List<ReminderModel>>(
      stream: _firestoreService.streamUserReminders(currentUser.uid),
      builder: (context, snapshot) {
        final allReminders = snapshot.data ?? [];
        if (snapshot.hasData) {
          _syncLocalNotifications(allReminders);
        }

        final todayStr = ReminderModel.todayKey();
        final dailyList = allReminders.where((r) => r.esDiario).toList();
        final dailyDoneCount = dailyList
            .where((r) => r.ultimaFechaCompletado == todayStr)
            .length;

        final archivedCount = allReminders
            .where((r) => r.isArchivedAt(archiveCutoff))
            .length;

        final nextUp = _findNextUpcoming(allReminders);

        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            foregroundColor: Colors.white,
            title: const Text(
              'TodoAlDia',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            actions: [
              IconButton(
                tooltip: archivedCount > 0
                    ? 'Recordatorios archivados ($archivedCount)'
                    : 'Recordatorios archivados',
                icon: Badge(
                  isLabelVisible: archivedCount > 0,
                  label: Text('$archivedCount'),
                  backgroundColor: palette.accent,
                  child: const Icon(Icons.inventory_2_outlined, size: 24),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        ArchivedRemindersScreen(userId: currentUser.uid),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Mi Perfil y Ajustes',
                icon: const Icon(Icons.manage_accounts_rounded, size: 26),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ProfileSettingsScreen(),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Cerrar sesión',
                icon: const Icon(Icons.logout_rounded),
                onPressed: _confirmSignOut,
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    AddReminderScreen(initialIsDaily: _showDailyTab),
              ),
            ),
            backgroundColor: palette.accent,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add_rounded, size: 26),
            label: Text(
              _showDailyTab ? 'Nueva Rutina' : 'Nuevo Puntual',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
                  // Cabecera con saludo, fecha actual y progreso diario
                  StreamBuilder<UserModel?>(
                    stream: _firestoreService.streamUserProfile(
                      currentUser.uid,
                    ),
                    builder: (context, userSnap) {
                      final userProfile = userSnap.data;
                      final rawFirestoreName = userProfile?.nombre.trim() ?? '';
                      final rawAuthName = currentUser.displayName?.trim() ?? '';
                      final emailFallback =
                          (currentUser.email != null &&
                              currentUser.email!.contains('@'))
                          ? currentUser.email!.split('@').first
                          : 'Usuario';

                      final displayNombre =
                          (rawFirestoreName.isNotEmpty &&
                              rawFirestoreName != 'Usuario')
                          ? rawFirestoreName
                          : (rawAuthName.isNotEmpty && rawAuthName != 'Usuario')
                          ? rawAuthName
                          : emailFallback;

                      final photoUrl =
                          userProfile?.photoUrl ?? currentUser.photoURL;

                      final subtitleHeader = dailyList.isNotEmpty
                          ? '${_formatTodayHeader()} • $dailyDoneCount/${dailyList.length} listas'
                          : _formatTodayHeader();

                      return Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ProfileSettingsScreen(),
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 23,
                                backgroundColor: isDark
                                    ? AppColors.darkSurface
                                    : palette.softTint,
                                backgroundImage: _buildAvatarProvider(photoUrl),
                                child: photoUrl == null
                                    ? Icon(
                                        Icons.person_rounded,
                                        color: activeTabFg,
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Hola, $displayNombre',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Text(
                                    subtitleHeader,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white.withValues(
                                        alpha: 0.9,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  if (snapshot.hasError)
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Error al cargar recordatorios: ${snapshot.error}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    )
                  else if (snapshot.connectionState ==
                          ConnectionState.waiting &&
                      !snapshot.hasData)
                    const Expanded(
                      child: Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    )
                  else
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final List<ReminderModel> visibleReminders;
                          if (_showDailyTab) {
                            visibleReminders =
                                List<ReminderModel>.from(dailyList)
                                  ..sort((a, b) {
                                    final minA =
                                        a.fechaHora.hour * 60 +
                                        a.fechaHora.minute;
                                    final minB =
                                        b.fechaHora.hour * 60 +
                                        b.fechaHora.minute;
                                    return minA.compareTo(minB);
                                  });
                          } else {
                            final activePuntual = allReminders.where(
                              (r) =>
                                  !r.esDiario && !r.isArchivedAt(archiveCutoff),
                            );
                            visibleReminders = _selectedFilter == null
                                ? activePuntual.toList()
                                : activePuntual
                                      .where(
                                        (r) => r.categoria == _selectedFilter,
                                      )
                                      .toList();
                          }

                          return Column(
                            children: [
                              if (nextUp != null)
                                _buildNextUpBanner(
                                  reminder: nextUp.reminder,
                                  nextOccurrence: nextUp.nextOccurrence,
                                  isDark: isDark,
                                  palette: palette,
                                ),

                              // Selector Principal: Diarios vs Puntuales
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(
                                      alpha: isDark ? 0.12 : 0.18,
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: () => setState(
                                            () => _showDailyTab = true,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _showDailyTab
                                                  ? activeTabBg
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  Icons.repeat_rounded,
                                                  size: 20,
                                                  color: _showDailyTab
                                                      ? activeTabFg
                                                      : Colors.white,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'Diarios',
                                                  style: TextStyle(
                                                    fontSize: 15.5,
                                                    fontWeight: FontWeight.bold,
                                                    color: _showDailyTab
                                                        ? activeTabFg
                                                        : Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: () => setState(
                                            () => _showDailyTab = false,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              color: !_showDailyTab
                                                  ? activeTabBg
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  Icons.event_note_rounded,
                                                  size: 20,
                                                  color: !_showDailyTab
                                                      ? activeTabFg
                                                      : Colors.white,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'Puntuales',
                                                  style: TextStyle(
                                                    fontSize: 15.5,
                                                    fontWeight: FontWeight.bold,
                                                    color: !_showDailyTab
                                                        ? activeTabFg
                                                        : Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // ComboBox explícito y compacto "Filtrar" por Categoría
                              if (!_showDailyTab)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    10,
                                    20,
                                    4,
                                  ),
                                  child: LayoutBuilder(
                                    builder: (context, constraints) {
                                      return DropdownMenu<ReminderCategory?>(
                                        width: constraints.maxWidth,
                                        initialSelection: _selectedFilter,
                                        leadingIcon: Icon(
                                          Icons.filter_list_rounded,
                                          color: activeTabFg,
                                        ),
                                        textStyle: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: isDark
                                              ? Colors.white
                                              : const Color(0xFF0F172A),
                                        ),
                                        inputDecorationTheme:
                                            InputDecorationTheme(
                                              filled: true,
                                              fillColor: isDark
                                                  ? AppColors.darkCard
                                                  : Colors.white,
                                              floatingLabelBehavior:
                                                  FloatingLabelBehavior.never,
                                              isDense: true,
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 14,
                                                    vertical: 10,
                                                  ),
                                              border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                borderSide: BorderSide.none,
                                              ),
                                              enabledBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                borderSide: BorderSide.none,
                                              ),
                                            ),
                                        menuStyle: MenuStyle(
                                          backgroundColor:
                                              WidgetStatePropertyAll(
                                                isDark
                                                    ? AppColors.darkCard
                                                    : Colors.white,
                                              ),
                                          elevation:
                                              const WidgetStatePropertyAll(6),
                                          shape: WidgetStatePropertyAll(
                                            RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                          ),
                                        ),
                                        dropdownMenuEntries: [
                                          const DropdownMenuEntry<
                                            ReminderCategory?
                                          >(
                                            value: null,
                                            label:
                                                'Filtrar: Todas las categorías',
                                          ),
                                          ...ReminderCategory.values.map(
                                            (cat) =>
                                                DropdownMenuEntry<
                                                  ReminderCategory?
                                                >(
                                                  value: cat,
                                                  label:
                                                      'Filtrar: ${cat.label}',
                                                ),
                                          ),
                                        ],
                                        onSelected: (val) => setState(
                                          () => _selectedFilter = val,
                                        ),
                                      );
                                    },
                                  ),
                                )
                              else
                                const SizedBox(height: 8),

                              Expanded(
                                child: visibleReminders.isEmpty
                                    ? Center(
                                        child: Padding(
                                          padding: const EdgeInsets.all(28),
                                          child: Container(
                                            padding: const EdgeInsets.all(24),
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? AppColors.darkCard
                                                        .withValues(alpha: 0.95)
                                                  : Colors.white.withValues(
                                                      alpha: 0.94,
                                                    ),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  _showDailyTab
                                                      ? Icons.repeat_rounded
                                                      : Icons
                                                            .event_available_rounded,
                                                  size: 58,
                                                  color: isDark
                                                      ? palette.darkPrimary
                                                      : palette.secondary,
                                                ),
                                                const SizedBox(height: 12),
                                                Text(
                                                  _showDailyTab
                                                      ? 'Sin rutinas diarias todavía'
                                                      : 'Sin recordatorios puntuales activos',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.bold,
                                                    color: activeTabFg,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  _showDailyTab
                                                      ? 'Toca "+ Nueva Rutina" para agregar avisos de todos los días como insulina, remedios o tomar agua.'
                                                      : 'Toca "+ Nuevo Puntual" para agendar una hora médica, un pago o un evento.',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    color: isDark
                                                        ? const Color(
                                                            0xFF94A3B8,
                                                          )
                                                        : const Color(
                                                            0xFF475569,
                                                          ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      )
                                    : ListView.builder(
                                        padding: const EdgeInsets.fromLTRB(
                                          20,
                                          6,
                                          20,
                                          88,
                                        ),
                                        itemCount: visibleReminders.length,
                                        itemBuilder: (context, index) {
                                          final item = visibleReminders[index];
                                          return ReminderCard(
                                            reminder: item,
                                            onTap: () => Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    AddReminderScreen(
                                                      reminderToEdit: item,
                                                    ),
                                              ),
                                            ),
                                            onToggleComplete: () =>
                                                _toggleComplete(item),
                                            onToggleAlarm: () =>
                                                _toggleAlarm(item),
                                            onArchiveToggle: () =>
                                                _archiveManually(item),
                                            onDelete: () =>
                                                _confirmDelete(item),
                                          );
                                        },
                                      ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
