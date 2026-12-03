import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:atiempo/models/user_model.dart';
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

          // Si Firestore está activo pero el documento aún no existe, lo crea automáticamente
          if (snapshot.connectionState == ConnectionState.active &&
              userProfile == null) {
            firestoreService.syncUserProfile(currentUser);
          }

          // Respaldo inmediato usando los datos de FirebaseAuth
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
                Text(
                  'Hola, $displayNombre',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Correo: $displayEmail',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 16),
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
                        if (proveedores.isEmpty)
                          const Text(
                            'Sin proveedores detectados',
                            style: TextStyle(color: Color(0xFF64748B)),
                          )
                        else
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
                const Center(
                  child: Text(
                    'Nivel 1 completado: Autenticación y Firestore activos.\nEn el Nivel 2 construiremos el Portal de Ajustes y Perfil.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }
}
