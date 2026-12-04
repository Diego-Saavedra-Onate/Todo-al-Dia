import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:atiempo/core/theme/app_colors.dart';
import 'package:atiempo/models/reminder_model.dart';
import 'package:atiempo/models/user_model.dart';
import 'package:atiempo/screens/profile/profile_settings_screen.dart';
import 'package:atiempo/screens/reminders/add_reminder_screen.dart';
import 'package:atiempo/services/auth_service.dart';
import 'package:atiempo/services/firestore_service.dart';
import 'package:atiempo/widgets/reminder_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();

  bool _showDailyTab = true; // true = Diarios, false = Puntuales
  ReminderCategory? _selectedFilter; // null = Todos

  ImageProvider? _buildAvatarProvider(String? photoUrl) {
    if (photoUrl == null || photoUrl.isEmpty) return null;
    if (photoUrl.startsWith('data:image')) {
      final base64Str = photoUrl.split(',').last;
      return MemoryImage(base64Decode(base64Str));
    }
    return NetworkImage(photoUrl);
  }

  Future<void> _confirmSignOut() async {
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
              backgroundColor: AppColors.primaryBlue,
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
        backgroundColor: estabaActiva
            ? AppColors.primaryBlue
            : AppColors.emeraldGreen,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmDelete(ReminderModel reminder) async {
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
              backgroundColor: AppColors.primaryBlue,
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
    final activeTabBg = isDark ? AppColors.darkCard : Colors.white;
    final activeTabFg = isDark ? AppColors.skyBlue : AppColors.primaryBlue;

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
            tooltip: 'Mi Perfil y Ajustes',
            icon: const Icon(Icons.manage_accounts_rounded, size: 28),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileSettingsScreen()),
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
            builder: (_) => AddReminderScreen(initialIsDaily: _showDailyTab),
          ),
        ),
        backgroundColor: AppColors.emeraldGreen,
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
          gradient: isDark
              ? AppColors.darkFullScreenGradient
              : AppColors.fullScreenGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Encabezado con perfil del usuario
              StreamBuilder<UserModel?>(
                stream: _firestoreService.streamUserProfile(currentUser.uid),
                builder: (context, snapshot) {
                  final userProfile = snapshot.data;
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

                  return Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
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
                            radius: 24,
                            backgroundColor: isDark
                                ? AppColors.darkSurface
                                : AppColors.lightSky,
                            backgroundImage: _buildAvatarProvider(photoUrl),
                            child: photoUrl == null
                                ? Icon(Icons.person_rounded, color: activeTabFg)
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Hola, $displayNombre',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              // Selector Principal: Diarios vs Puntuales
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.18),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _showDailyTab = true),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: _showDailyTab
                                  ? activeTabBg
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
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
                                    fontSize: 16,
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
                          onTap: () => setState(() => _showDailyTab = false),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: !_showDailyTab
                                  ? activeTabBg
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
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
                                    fontSize: 16,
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

              // Barra de Filtros por Categoría (solo en Puntuales)
              if (!_showDailyTab)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('Todos'),
                        selected: _selectedFilter == null,
                        selectedColor: isDark
                            ? AppColors.skyBlue.withValues(alpha: 0.25)
                            : AppColors.lightSky,
                        checkmarkColor: activeTabFg,
                        backgroundColor: isDark
                            ? AppColors.darkCard
                            : Colors.white.withValues(alpha: 0.9),
                        onSelected: (_) =>
                            setState(() => _selectedFilter = null),
                      ),
                      const SizedBox(width: 8),
                      ...ReminderCategory.values.map(
                        (cat) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(cat.label),
                            selected: _selectedFilter == cat,
                            selectedColor: isDark
                                ? AppColors.skyBlue.withValues(alpha: 0.25)
                                : AppColors.lightSky,
                            checkmarkColor: activeTabFg,
                            backgroundColor: isDark
                                ? AppColors.darkCard
                                : Colors.white.withValues(alpha: 0.9),
                            onSelected: (_) =>
                                setState(() => _selectedFilter = cat),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                const SizedBox(height: 8),

              // Lista de Recordatorios en tiempo real
              Expanded(
                child: StreamBuilder<List<ReminderModel>>(
                  stream: _firestoreService.streamUserReminders(
                    currentUser.uid,
                  ),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Error al cargar recordatorios: ${snapshot.error}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      );
                    }

                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      );
                    }

                    final allReminders = snapshot.data ?? [];

                    final List<ReminderModel> visibleReminders;
                    if (_showDailyTab) {
                      visibleReminders =
                          allReminders.where((r) => r.esDiario).toList()
                            ..sort((a, b) {
                              final minA =
                                  a.fechaHora.hour * 60 + a.fechaHora.minute;
                              final minB =
                                  b.fechaHora.hour * 60 + b.fechaHora.minute;
                              return minA.compareTo(minB);
                            });
                    } else {
                      final puntual = allReminders.where((r) => !r.esDiario);
                      visibleReminders = _selectedFilter == null
                          ? puntual.toList()
                          : puntual
                                .where((r) => r.categoria == _selectedFilter)
                                .toList();
                    }

                    if (visibleReminders.isEmpty) {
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
                                  _showDailyTab
                                      ? Icons.repeat_rounded
                                      : Icons.event_available_rounded,
                                  size: 64,
                                  color: AppColors.skyBlue,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _showDailyTab
                                      ? 'Sin rutinas diarias todavía'
                                      : 'Sin recordatorios puntuales todavía',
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
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 88),
                      itemCount: visibleReminders.length,
                      itemBuilder: (context, index) {
                        final item = visibleReminders[index];
                        return ReminderCard(
                          reminder: item,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AddReminderScreen(reminderToEdit: item),
                            ),
                          ),
                          onToggleAlarm: () => _toggleAlarm(item),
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
