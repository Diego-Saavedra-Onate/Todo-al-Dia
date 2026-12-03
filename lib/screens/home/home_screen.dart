import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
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

  ReminderCategory? _selectedFilter; // null = Todos

  ImageProvider? _buildAvatarProvider(String? photoUrl) {
    if (photoUrl == null || photoUrl.isEmpty) return null;
    if (photoUrl.startsWith('data:image')) {
      final base64Str = photoUrl.split(',').last;
      return MemoryImage(base64Decode(base64Str));
    }
    return NetworkImage(photoUrl);
  }

  Future<void> _confirmDelete(ReminderModel reminder) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar recordatorio'),
        content: Text('¿Seguro que deseas eliminar "${reminder.titulo}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('ATiempo'),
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
            onPressed: () => _authService.signOut(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddReminderScreen()),
        ),
        backgroundColor: const Color(0xFF1D4ED8),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded, size: 26),
        label: const Text(
          'Nuevo',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          // Encabezado con perfil del usuario
          StreamBuilder<UserModel?>(
            stream: _firestoreService.streamUserProfile(currentUser.uid),
            builder: (context, snapshot) {
              final userProfile = snapshot.data;
              final displayNombre =
                  (userProfile?.nombre != null &&
                      userProfile!.nombre.trim().isNotEmpty)
                  ? userProfile.nombre
                  : (currentUser.displayName ?? 'Usuario');
              final photoUrl = userProfile?.photoUrl ?? currentUser.photoURL;

              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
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
                        backgroundColor: const Color(0xFFDBEAFE),
                        backgroundImage: _buildAvatarProvider(photoUrl),
                        child: photoUrl == null
                            ? const Icon(
                                Icons.person_rounded,
                                color: Color(0xFF1D4ED8),
                              )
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
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // Barra de Filtros por Categoría
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Todos'),
                  selected: _selectedFilter == null,
                  onSelected: (_) => setState(() => _selectedFilter = null),
                ),
                const SizedBox(width: 8),
                ...ReminderCategory.values.map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(cat.label),
                      selected: _selectedFilter == cat,
                      onSelected: (_) => setState(() => _selectedFilter = cat),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Lista de Recordatorios en tiempo real
          Expanded(
            child: StreamBuilder<List<ReminderModel>>(
              stream: _firestoreService.streamUserReminders(currentUser.uid),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Si es la primera vez que cargas la lista, revisa la consola de VS Code para crear el índice de Firestore.\n\nDetalle: ${snapshot.error}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFF64748B)),
                      ),
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final allReminders = snapshot.data ?? [];
                final filteredReminders = _selectedFilter == null
                    ? allReminders
                    : allReminders
                          .where((r) => r.categoria == _selectedFilter)
                          .toList();

                if (filteredReminders.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.event_available_rounded,
                            size: 64,
                            color: Colors.blue.shade200,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No tienes recordatorios aquí todavía',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Toca el botón "+ Nuevo" abajo para agendar una cita médica, un pago o un evento.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 88),
                  itemCount: filteredReminders.length,
                  itemBuilder: (context, index) {
                    final item = filteredReminders[index];
                    return ReminderCard(
                      reminder: item,
                      onToggleCompleted: (val) => _firestoreService
                          .toggleReminderCompleted(item.id, val),
                      onDelete: () => _confirmDelete(item),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
