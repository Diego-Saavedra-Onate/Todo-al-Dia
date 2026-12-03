import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:atiempo/models/user_model.dart';
import 'package:atiempo/screens/profile/profile_settings_screen.dart';
import 'package:atiempo/services/auth_service.dart';
import 'package:atiempo/services/firestore_service.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _formatProviderName(String providerId) {
    switch (providerId) {
      case 'google.com':
        return 'Google';
      case 'password':
        return 'Correo y Contraseña';
      case 'yahoo.com':
        return 'Yahoo';
      case 'microsoft.com':
        return 'Outlook / Microsoft';
      default:
        return providerId;
    }
  }

  ImageProvider? _buildAvatarProvider(String? photoUrl) {
    if (photoUrl == null || photoUrl.isEmpty) return null;
    if (photoUrl.startsWith('data:image')) {
      final base64Str = photoUrl.split(',').last;
      return MemoryImage(base64Decode(base64Str));
    }
    return NetworkImage(photoUrl);
  }

  @override
  Widget build(BuildContext context) {
    final AuthService authService = AuthService();
    final FirestoreService firestoreService = FirestoreService();
    final User? currentUser = authService.currentUser;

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
            onPressed: () => authService.signOut(),
          ),
        ],
      ),
      body: StreamBuilder<UserModel?>(
        stream: firestoreService.streamUserProfile(currentUser.uid),
        builder: (context, snapshot) {
          final userProfile = snapshot.data;

          if (snapshot.connectionState == ConnectionState.active &&
              userProfile == null) {
            firestoreService.syncUserProfile(currentUser);
          }

          final String displayNombre =
              (userProfile?.nombre != null &&
                  userProfile!.nombre.trim().isNotEmpty)
              ? userProfile.nombre
              : (currentUser.displayName?.trim().isNotEmpty == true
                    ? currentUser.displayName!
                    : (currentUser.email?.split('@').first ?? 'Usuario'));

          final String displayEmail =
              (userProfile?.email != null && userProfile!.email.isNotEmpty)
              ? userProfile.email
              : (currentUser.email ?? '');

          final String? photoUrl =
              userProfile?.photoUrl ?? currentUser.photoURL;

          final List<String> proveedores =
              (userProfile?.proveedoresVinculados.isNotEmpty ?? false)
              ? userProfile!.proveedoresVinculados
              : currentUser.providerData
                    .map((p) => p.providerId)
                    .where((id) => id != 'firebase')
                    .toList();

          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: const Color(0xFFDBEAFE),
                      backgroundImage: _buildAvatarProvider(photoUrl),
                      child: photoUrl == null
                          ? const Icon(
                              Icons.person_rounded,
                              size: 30,
                              color: Color(0xFF1D4ED8),
                            )
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hola, $displayNombre',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          Text(
                            displayEmail,
                            style: const TextStyle(
                              fontSize: 15,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Métodos de acceso vinculados:',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: proveedores
                              .map(
                                (p) => Chip(
                                  avatar: const Icon(
                                    Icons.verified_user_rounded,
                                    size: 18,
                                    color: Color(0xFF1D4ED8),
                                  ),
                                  label: Text(_formatProviderName(p)),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ProfileSettingsScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('Editar Perfil, Foto y Cuentas'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1D4ED8),
                    foregroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                const Center(
                  child: Text(
                    'Nivel 2 activo: Portal de Ajustes y Perfil.\nEn el Nivel 3 construiremos la Agenda de Recordatorios.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          );
        },
      ),
    );
  }
}
