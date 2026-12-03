import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:atiempo/models/user_model.dart';
import 'package:atiempo/services/auth_service.dart';
import 'package:atiempo/services/firestore_service.dart';
import 'package:atiempo/services/storage_service.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  final StorageService _storageService = StorageService();
  final ImagePicker _picker = ImagePicker();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _initializedFields = false;

  ImageProvider? _buildAvatarProvider(String? photoUrl) {
    if (photoUrl == null || photoUrl.isEmpty) return null;
    if (photoUrl.startsWith('data:image')) {
      final base64Str = photoUrl.split(',').last;
      return MemoryImage(base64Decode(base64Str));
    }
    return NetworkImage(photoUrl);
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontSize: 15)),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    final user = _authService.currentUser;
    if (user == null) return;

    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        maxWidth: 320,
        maxHeight: 320,
        imageQuality: 70,
      );
      if (picked == null) return;

      setState(() => _isLoading = true);
      final url = await _storageService.uploadProfilePhoto(
        uid: user.uid,
        imageFile: File(picked.path),
      );
      await _authService.updatePhotoUrl(url);
      _showSnack('Foto de perfil actualizada.');
    } catch (e) {
      _showSnack('No se pudo subir la foto: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showPhotoSourceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Cambiar foto de perfil',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_rounded,
                  color: Color(0xFF1D4ED8),
                ),
                title: const Text('Elegir de la Galería'),
                onTap: () {
                  Navigator.pop(context);
                  _pickAndUploadPhoto(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_rounded,
                  color: Color(0xFF0D9488),
                ),
                title: const Text('Tomar una Foto'),
                onTap: () {
                  Navigator.pop(context);
                  _pickAndUploadPhoto(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveName() async {
    final nuevoNombre = _nameController.text.trim();
    if (nuevoNombre.isEmpty) {
      _showSnack('Escribe un nombre válido.', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      await _authService.updateDisplayName(nuevoNombre);
      _showSnack('Nombre actualizado correctamente.');
    } catch (e) {
      _showSnack('Error al guardar el nombre: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<bool> _askReauthenticationDialog() async {
    final passCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar identidad'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Por seguridad, ingresa tu contraseña actual para realizar este cambio:',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Contraseña actual',
                prefixIcon: Icon(Icons.lock_outline),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );

    if (confirmed != true || passCtrl.text.isEmpty) return false;
    try {
      await _authService.reauthenticateWithPassword(passCtrl.text);
      return true;
    } catch (e) {
      _showSnack('Contraseña actual incorrecta.', isError: true);
      return false;
    }
  }

  Future<void> _changeEmail() async {
    final nuevoCorreo = _emailController.text.trim();
    if (!nuevoCorreo.contains('@')) {
      _showSnack('Ingresa un correo electrónico válido.', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      await _authService.updateEmail(nuevoCorreo);
      _showSnack(
        'Se envió un enlace de verificación a $nuevoCorreo. Confírmalo para aplicar el cambio.',
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        final ok = await _askReauthenticationDialog();
        if (ok) {
          await _authService.updateEmail(nuevoCorreo);
          _showSnack('Enlace de verificación enviado a $nuevoCorreo.');
        }
      } else {
        _showSnack('Error al cambiar correo: ${e.message}', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _changePassword() async {
    final nuevaPass = _passwordController.text;
    if (nuevaPass.length < 6) {
      _showSnack(
        'La nueva contraseña debe tener al menos 6 caracteres.',
        isError: true,
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      await _authService.updatePassword(nuevaPass);
      _passwordController.clear();
      _showSnack('Contraseña actualizada con éxito.');
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        final ok = await _askReauthenticationDialog();
        if (ok) {
          await _authService.updatePassword(nuevaPass);
          _passwordController.clear();
          _showSnack('Contraseña actualizada con éxito.');
        }
      } else {
        _showSnack(
          'Error al actualizar contraseña: ${e.message}',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleProvider({
    required String providerId,
    required String providerLabel,
    required bool isCurrentlyLinked,
    required int totalLinked,
  }) async {
    if (isCurrentlyLinked && totalLinked <= 1) {
      _showSnack(
        'Debes mantener al menos un método de inicio de sesión activo.',
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      if (isCurrentlyLinked) {
        await _authService.unlinkProvider(providerId);
        _showSnack('Se desvinculó $providerLabel.');
      } else {
        if (providerId == 'google.com') {
          await _authService.signInOrLinkWithGoogle();
        } else {
          await _authService.signInOrLinkWithOAuth(providerId);
        }
        _showSnack('¡$providerLabel vinculado correctamente!');
      }
    } on FirebaseAuthException catch (e) {
      _showSnack(
        e.code == 'credential-already-in-use'
            ? 'Esa cuenta de $providerLabel ya está vinculada a otro usuario.'
            : 'Error con $providerLabel: ${e.message ?? e.code}',
        isError: true,
      );
    } catch (e) {
      _showSnack(
        'No se pudo completar la operación con $providerLabel.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = _authService.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Mi Perfil y Ajustes')),
      body: StreamBuilder<UserModel?>(
        stream: _firestoreService.streamUserProfile(user.uid),
        builder: (context, snapshot) {
          final profile = snapshot.data;
          final linkedProviders =
              (profile?.proveedoresVinculados.isNotEmpty ?? false)
              ? profile!.proveedoresVinculados
              : user.providerData
                    .map((p) => p.providerId)
                    .where((id) => id != 'firebase')
                    .toList();

          if (!_initializedFields && (profile != null || user.email != null)) {
            _nameController.text =
                (profile?.nombre != null && profile!.nombre != 'Usuario')
                ? profile.nombre
                : (user.displayName ?? '');
            _emailController.text = profile?.email ?? user.email ?? '';
            _initializedFields = true;
          }

          final photoUrl = profile?.photoUrl ?? user.photoURL;
          final hasPasswordProvider = linkedProviders.contains('password');

          return Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Avatar y botón de cámara
                    Center(
                      child: Stack(
                        children: [
                          CircleAvatar(
                            radius: 54,
                            backgroundColor: const Color(0xFFDBEAFE),
                            backgroundImage: _buildAvatarProvider(photoUrl),
                            child: photoUrl == null
                                ? const Icon(
                                    Icons.person_rounded,
                                    size: 56,
                                    color: Color(0xFF1D4ED8),
                                  )
                                : null,
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Material(
                              color: const Color(0xFF1D4ED8),
                              shape: const CircleBorder(),
                              child: IconButton(
                                icon: const Icon(
                                  Icons.camera_alt_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                onPressed: _isLoading
                                    ? null
                                    : _showPhotoSourceSheet,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Sección 1: Nombre
                    Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Nombre visible',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _nameController,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Tu nombre',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _isLoading ? null : _saveName,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1D4ED8),
                                foregroundColor: Colors.white,
                              ),
                              child: const Text('Guardar Nombre'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Sección 2: Cuentas Vinculadas
                    Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Cuentas de acceso vinculadas',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Vincula varios correos para entrar con cualquiera sin perder tus recordatorios.',
                              style: TextStyle(
                                fontSize: 14,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 12),
                            _buildProviderTile(
                              providerId: 'google.com',
                              label: 'Google',
                              icon: Icons.g_mobiledata_rounded,
                              iconColor: Colors.red.shade600,
                              isLinked: linkedProviders.contains('google.com'),
                              totalLinked: linkedProviders.length,
                            ),
                            const Divider(),
                            _buildProviderTile(
                              providerId: 'yahoo.com',
                              label: 'Yahoo',
                              icon: Icons.alternate_email_rounded,
                              iconColor: Colors.purple.shade700,
                              isLinked: linkedProviders.contains('yahoo.com'),
                              totalLinked: linkedProviders.length,
                            ),
                            const Divider(),
                            _buildProviderTile(
                              providerId: 'microsoft.com',
                              label: 'Outlook / Hotmail',
                              icon: Icons.window_rounded,
                              iconColor: Colors.blue.shade700,
                              isLinked: linkedProviders.contains(
                                'microsoft.com',
                              ),
                              totalLinked: linkedProviders.length,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Sección 3: Correo y Contraseña
                    Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Seguridad y Credenciales',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Correo electrónico',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              onPressed: _isLoading ? null : _changeEmail,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 48),
                              ),
                              child: const Text('Actualizar Correo'),
                            ),
                            if (hasPasswordProvider) ...[
                              const SizedBox(height: 16),
                              TextField(
                                controller: _passwordController,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: 'Nueva contraseña (mín. 6)',
                                  prefixIcon: Icon(Icons.lock_reset_rounded),
                                ),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton(
                                onPressed: _isLoading ? null : _changePassword,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(double.infinity, 48),
                                ),
                                child: const Text('Cambiar Contraseña'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
              if (_isLoading)
                Container(
                  color: Colors.black26,
                  child: const Center(child: CircularProgressIndicator()),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildProviderTile({
    required String providerId,
    required String label,
    required IconData icon,
    required Color iconColor,
    required bool isLinked,
    required int totalLinked,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: iconColor, size: 30),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        isLinked ? 'Conectado' : 'No vinculado',
        style: TextStyle(
          color: isLinked ? Colors.green.shade700 : const Color(0xFF64748B),
        ),
      ),
      trailing: isLinked
          ? TextButton(
              onPressed: _isLoading
                  ? null
                  : () => _toggleProvider(
                      providerId: providerId,
                      providerLabel: label,
                      isCurrentlyLinked: true,
                      totalLinked: totalLinked,
                    ),
              child: const Text(
                'Desvincular',
                style: TextStyle(color: Colors.red),
              ),
            )
          : ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () => _toggleProvider(
                      providerId: providerId,
                      providerLabel: label,
                      isCurrentlyLinked: false,
                      totalLinked: totalLinked,
                    ),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(100, 40),
                backgroundColor: const Color(0xFFEFF6FF),
                foregroundColor: const Color(0xFF1D4ED8),
                elevation: 0,
              ),
              child: const Text('Vincular'),
            ),
    );
  }
}
