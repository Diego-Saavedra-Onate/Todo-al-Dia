import 'dart:convert';
import 'dart:io';
import 'package:atiempo/services/notification_service.dart';
import 'package:atiempo/services/sound_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:atiempo/core/theme/app_colors.dart';
import 'package:atiempo/models/user_model.dart';
import 'package:atiempo/services/auth_service.dart';
import 'package:atiempo/services/firestore_service.dart';
import 'package:atiempo/services/storage_service.dart';
import 'package:atiempo/services/font_size_service.dart';
import 'package:atiempo/services/theme_service.dart';
import 'package:atiempo/services/update_service.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen>
    with WidgetsBindingObserver {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  final StorageService _storageService = StorageService();
  final UpdateService _updateService = UpdateService();
  final ImagePicker _picker = ImagePicker();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _checkingUpdate = false;
  bool _initializedFields = false;

  bool _dndAllowed = false;
  bool _batteryUnrestricted = false;
  bool _exactAlarmsAllowed = false;

  String _installedVersion = 'Cargando...';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadInstalledVersion();
    _refreshAlarmHealth();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAlarmHealth();
    }
  }

  Future<void> _loadInstalledVersion() async {
    final label = await _updateService.getInstalledVersionLabel();
    if (mounted) {
      setState(() => _installedVersion = label);
    }
  }

  Future<void> _refreshAlarmHealth() async {
    final notifSvc = NotificationService();
    final dnd = await notifSvc.isDndBypassAllowed();
    final battery = await notifSvc.isBatteryOptimizationIgnored();
    final exact = await notifSvc.canScheduleExactAlarms();

    if (mounted) {
      setState(() {
        _dndAllowed = dnd;
        _batteryUnrestricted = battery;
        _exactAlarmsAllowed = exact;
      });
    }
  }

  Future<void> _openDndPermissionSettings() async {
    await NotificationService().openDndSettings();
  }

  Future<void> _openBatterySettings() async {
    await NotificationService().openBatteryOptimizationSettings();
  }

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
        backgroundColor: isError
            ? AppColors.primaryBlue
            : AppColors.emeraldGreen,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleCheckUpdates() async {
    setState(() => _checkingUpdate = true);
    try {
      final info = await _updateService.checkForUpdates();
      if (!mounted) return;

      if (!info.hasUpdate) {
        _showSnack('Ya tienes la última versión (${info.currentVersion}).');
        return;
      }

      final download = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Nueva versión v${info.latestVersion} disponible'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Versión instalada: v${info.currentVersion}\nNueva versión: v${info.latestVersion}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              const Text(
                'Novedades:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(info.releaseNotes),
              const SizedBox(height: 12),
              const Text(
                'Al descargar el archivo, toca "Actualizar" para conservar todos tus recordatorios.',
                style: TextStyle(fontSize: 13),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Más tarde'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emeraldGreen,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.download_rounded),
              label: const Text('Descargar'),
            ),
          ],
        ),
      );

      if (download == true) {
        final opened = await _updateService.launchApkDownload(info.apkUrl);
        if (!opened) {
          _showSnack('No se pudo abrir el enlace de descarga.', isError: true);
        }
      }
    } catch (e) {
      _showSnack('No se pudo verificar actualizaciones: $e', isError: true);
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _testAlert({required bool insistent}) async {
    try {
      final status = await NotificationService().testNotificationNow(
        insistent: insistent,
      );
      await _refreshAlarmHealth();
      _showSnack(status);
    } catch (e) {
      _showSnack('Error de notificación: $e', isError: true);
    }
  }

  Future<void> _selectSystemTone() async {
    try {
      final changed = await SoundService().pickSystemRingtone();
      if (changed) {
        _showSnack('Tono del sistema actualizado.');
      }
    } catch (e) {
      _showSnack('No se pudo abrir el selector de tonos: $e', isError: true);
    }
  }

  Future<void> _selectAudioFile() async {
    try {
      final changed = await SoundService().pickCustomAudioFile();
      if (changed) {
        _showSnack('Archivo de audio configurado como tono.');
      }
    } catch (e) {
      _showSnack('No se pudo cargar el archivo de audio: $e', isError: true);
    }
  }

  Future<void> _resetDefaultTone() async {
    await SoundService().resetToDefault();
    _showSnack('Se restableció el tono predeterminado.');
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Cambiar foto de perfil',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : AppColors.primaryBlue,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(
                  Icons.photo_library_rounded,
                  color: isDark ? AppColors.skyBlue : AppColors.royalBlue,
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
                  color: AppColors.emeraldGreen,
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

  Future<void> _toggleGoogleProvider({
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
        await _authService.unlinkProvider('google.com');
        _showSnack('Se desvinculó Google.');
      } else {
        await _authService.signInOrLinkWithGoogle();
        _showSnack('¡Google vinculado correctamente!');
      }
    } on FirebaseAuthException catch (e) {
      _showSnack(
        e.code == 'credential-already-in-use'
            ? 'Esa cuenta de Google ya está vinculada a otro usuario.'
            : 'Error con Google: ${e.message ?? e.code}',
        isError: true,
      );
    } catch (e) {
      _showSnack(
        'No se pudo completar la operación con Google.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmAndDeleteAccount(bool hasPasswordProvider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Eliminar cuenta permanentemente',
          style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Esta acción eliminará tu cuenta, tus rutinas diarias y todos tus recordatorios guardados. No se puede deshacer.\n\n¿Deseas continuar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sí, eliminar todo'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);
    try {
      await _authService.deleteAccount();
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        try {
          bool reauthOk = false;
          if (hasPasswordProvider) {
            reauthOk = await _askReauthenticationDialog();
          } else {
            await _authService.reauthenticateWithGoogle();
            reauthOk = true;
          }
          if (reauthOk) {
            await _authService.deleteAccount();
            if (mounted) {
              Navigator.of(context).popUntil((route) => route.isFirst);
            }
          }
        } catch (reauthErr) {
          _showSnack(
            'No se pudo verificar tu identidad para eliminar la cuenta.',
            isError: true,
          );
        }
      } else {
        _showSnack(
          'Error al eliminar la cuenta: ${e.message ?? e.code}',
          isError: true,
        );
      }
    } catch (e) {
      _showSnack('Ocurrió un error al eliminar la cuenta: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildAlarmHealthCard({
    required bool isDark,
    required Color cardColor,
    required Color titleColor,
    required Color subtitleColor,
  }) {
    final checks = [_dndAllowed, _batteryUnrestricted, _exactAlarmsAllowed];
    final pendingCount = checks.where((ok) => !ok).length;
    final allOk = pendingCount == 0;

    return Card(
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: allOk
              ? AppColors.emeraldGreen.withValues(alpha: 0.7)
              : Colors.orange.withValues(alpha: 0.8),
          width: 1.4,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: (allOk ? AppColors.emeraldGreen : Colors.orange)
                        .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    allOk
                        ? Icons.verified_user_rounded
                        : Icons.health_and_safety_outlined,
                    color: allOk ? AppColors.emeraldGreen : Colors.orange,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Salud de Alarmas',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: titleColor,
                        ),
                      ),
                      Text(
                        allOk
                            ? 'Todo listo para sonar incluso con pantalla apagada'
                            : 'Requiere $pendingCount ${pendingCount == 1 ? "ajuste" : "ajustes"} para máxima fiabilidad',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: allOk ? AppColors.emeraldGreen : Colors.orange,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Revalidar estado',
                  onPressed: _refreshAlarmHealth,
                  icon: Icon(Icons.sync_rounded, color: titleColor),
                ),
              ],
            ),
            const Divider(height: 22),
            _buildHealthRow(
              title: 'Omitir No Molestar',
              subtitle: _dndAllowed
                  ? 'Activo: sonará aunque el teléfono esté en silencio'
                  : 'Toca Activar para permitir sonar en modo silencio',
              isOk: _dndAllowed,
              titleColor: titleColor,
              subtitleColor: subtitleColor,
              onAction: _dndAllowed ? null : _openDndPermissionSettings,
            ),
            const SizedBox(height: 10),
            _buildHealthRow(
              title: 'Batería sin restricciones',
              subtitle: _batteryUnrestricted
                  ? 'Activo: Android no suspenderá las alarmas'
                  : 'Toca Activar para evitar cierres en segundo plano',
              isOk: _batteryUnrestricted,
              titleColor: titleColor,
              subtitleColor: subtitleColor,
              onAction: _batteryUnrestricted ? null : _openBatterySettings,
            ),
            const SizedBox(height: 10),
            _buildHealthRow(
              title: 'Alarmas exactas (AlarmManager)',
              subtitle: _exactAlarmsAllowed
                  ? 'Activo: disparo puntual y subida automática de volumen'
                  : 'Concede permiso de alarmas exactas en Ajustes',
              isOk: _exactAlarmsAllowed,
              titleColor: titleColor,
              subtitleColor: subtitleColor,
              onAction: _exactAlarmsAllowed
                  ? null
                  : () async {
                      await NotificationService().init();
                      await _refreshAlarmHealth();
                    },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading
                        ? null
                        : () => _testAlert(insistent: false),
                    icon: const Icon(
                      Icons.notifications_active_outlined,
                      size: 18,
                    ),
                    label: const Text('Probar aviso'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      foregroundColor: titleColor,
                      side: const BorderSide(color: AppColors.skyBlue),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading
                        ? null
                        : () => _testAlert(insistent: true),
                    icon: const Icon(Icons.alarm_on_rounded, size: 18),
                    label: const Text('Probar alarma'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      foregroundColor: titleColor,
                      side: const BorderSide(color: AppColors.emeraldGreen),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHealthRow({
    required String title,
    required String subtitle,
    required bool isOk,
    required Color titleColor,
    required Color subtitleColor,
    VoidCallback? onAction,
  }) {
    return Row(
      children: [
        Icon(
          isOk ? Icons.check_circle_rounded : Icons.error_outline_rounded,
          color: isOk ? AppColors.emeraldGreen : Colors.orange,
          size: 22,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: titleColor,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: subtitleColor),
              ),
            ],
          ),
        ),
        if (!isOk && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: Colors.orange.shade800,
              backgroundColor: Colors.orange.withValues(alpha: 0.14),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Activar',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
      ],
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.darkCard : Colors.white;
    final titleColor = isDark ? Colors.white : AppColors.primaryBlue;
    final subtitleColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);
    final iconAccent = isDark ? AppColors.skyBlue : AppColors.royalBlue;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        title: const Text(
          'Mi Perfil y Ajustes',
          style: TextStyle(fontWeight: FontWeight.bold),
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
          child: StreamBuilder<UserModel?>(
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

              if (!_initializedFields &&
                  (profile != null || user.email != null)) {
                _nameController.text =
                    (profile?.nombre != null && profile!.nombre != 'Usuario')
                    ? profile.nombre
                    : (user.displayName ?? '');
                _emailController.text = profile?.email ?? user.email ?? '';
                _initializedFields = true;
              }

              final photoUrl = profile?.photoUrl ?? user.photoURL;
              final hasPasswordProvider = linkedProviders.contains('password');
              final isGoogleLinked = linkedProviders.contains('google.com');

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
                                backgroundColor: isDark
                                    ? AppColors.darkSurface
                                    : AppColors.lightSky,
                                backgroundImage: _buildAvatarProvider(photoUrl),
                                child: photoUrl == null
                                    ? Icon(
                                        Icons.person_rounded,
                                        size: 56,
                                        color: isDark
                                            ? AppColors.skyBlue
                                            : AppColors.primaryBlue,
                                      )
                                    : null,
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Material(
                                  color: AppColors.emeraldGreen,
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

                        // Sección 1: Salud de Alarmas (Diagnóstico unificado)
                        _buildAlarmHealthCard(
                          isDark: isDark,
                          cardColor: cardColor,
                          titleColor: titleColor,
                          subtitleColor: subtitleColor,
                        ),
                        const SizedBox(height: 16),

                        // Sección 2: Tono y Volumen de Alarma (70% - 100%)
                        Card(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: ValueListenableBuilder<String>(
                              valueListenable: SoundService().soundNameNotifier,
                              builder: (context, currentSoundName, _) {
                                final isCustom =
                                    SoundService().soundType != 'default';
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.music_note_rounded,
                                          color: titleColor,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Tono y volumen de alarma',
                                          style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.bold,
                                            color: titleColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.darkSurface
                                            : AppColors.softMintBg,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: isDark
                                              ? const Color(0xFF334155)
                                              : AppColors.lightSky,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.volume_up_rounded,
                                            color: AppColors.emeraldGreen,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              currentSoundName,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                color: titleColor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: _isLoading
                                                ? null
                                                : _selectSystemTone,
                                            icon: const Icon(
                                              Icons.library_music_outlined,
                                              size: 18,
                                            ),
                                            label: const Text('Del sistema'),
                                            style: OutlinedButton.styleFrom(
                                              minimumSize: const Size(0, 46),
                                              foregroundColor: titleColor,
                                              side: const BorderSide(
                                                color: AppColors.skyBlue,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: _isLoading
                                                ? null
                                                : _selectAudioFile,
                                            icon: const Icon(
                                              Icons.audio_file_outlined,
                                              size: 18,
                                            ),
                                            label: const Text('Archivo audio'),
                                            style: OutlinedButton.styleFrom(
                                              minimumSize: const Size(0, 46),
                                              foregroundColor: titleColor,
                                              side: const BorderSide(
                                                color: AppColors.emeraldGreen,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (isCustom) ...[
                                      const SizedBox(height: 6),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton.icon(
                                          onPressed: _isLoading
                                              ? null
                                              : _resetDefaultTone,
                                          icon: const Icon(
                                            Icons.restart_alt_rounded,
                                            size: 18,
                                          ),
                                          label: const Text(
                                            'Usar tono predeterminado',
                                          ),
                                        ),
                                      ),
                                    ],
                                    const Divider(height: 24),
                                    ValueListenableBuilder<int>(
                                      valueListenable: SoundService()
                                          .alarmVolumePercentNotifier,
                                      builder: (context, volPercent, _) {
                                        return Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                  'Nivel de refuerzo de alarma',
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.bold,
                                                    color: titleColor,
                                                  ),
                                                ),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 4,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: AppColors
                                                        .emeraldGreen
                                                        .withValues(
                                                          alpha: 0.16,
                                                        ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          10,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    '$volPercent%',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: AppColors
                                                          .emeraldGreen,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            Slider(
                                              value: volPercent.toDouble(),
                                              min: 70,
                                              max: 100,
                                              divisions: 6,
                                              activeColor:
                                                  AppColors.emeraldGreen,
                                              label: '$volPercent%',
                                              onChanged: (val) => SoundService()
                                                  .setAlarmVolumePercent(
                                                    val.round(),
                                                  ),
                                            ),
                                            Text(
                                              'Al sonar una alarma insistente, el volumen del teléfono subirá automáticamente al $volPercent% y luego volverá a su nivel normal.',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: subtitleColor,
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Sección 3: Nombre
                        Card(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Nombre visible',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: titleColor,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: _nameController,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: InputDecoration(
                                    labelText: 'Tu nombre',
                                    prefixIcon: Icon(
                                      Icons.badge_outlined,
                                      color: iconAccent,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton(
                                  onPressed: _isLoading ? null : _saveName,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryBlue,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Guardar Nombre'),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Sección 4: Apariencia y Accesibilidad (Modo Oscuro + Tamaño de letra)
                        Card(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ValueListenableBuilder<ThemeMode>(
                                  valueListenable:
                                      ThemeService().themeModeNotifier,
                                  builder: (context, mode, _) {
                                    final darkEnabled = mode == ThemeMode.dark;
                                    return SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      value: darkEnabled,
                                      activeThumbColor: AppColors.emeraldGreen,
                                      secondary: Icon(
                                        darkEnabled
                                            ? Icons.dark_mode_rounded
                                            : Icons.light_mode_rounded,
                                        color: darkEnabled
                                            ? AppColors.skyBlue
                                            : AppColors.primaryBlue,
                                      ),
                                      title: Text(
                                        'Modo oscuro',
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.bold,
                                          color: titleColor,
                                        ),
                                      ),
                                      subtitle: Text(
                                        darkEnabled
                                            ? 'Activado (descansa la vista de noche)'
                                            : 'Desactivado (tema claro)',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: subtitleColor,
                                        ),
                                      ),
                                      onChanged: (val) =>
                                          ThemeService().setDarkMode(val),
                                    );
                                  },
                                ),
                                const Divider(height: 24),
                                ValueListenableBuilder<double>(
                                  valueListenable:
                                      FontSizeService().scaleNotifier,
                                  builder: (context, currentScale, _) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.format_size_rounded,
                                              color: titleColor,
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              'Tamaño de letra',
                                              style: TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.bold,
                                                color: titleColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Elige el tamaño más cómodo para leer sin esfuerzo:',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: subtitleColor,
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            _buildFontOptionChip(
                                              label: 'Pequeña',
                                              scale: 0.88,
                                              currentScale: currentScale,
                                              isDark: isDark,
                                            ),
                                            _buildFontOptionChip(
                                              label: 'Normal',
                                              scale: 1.0,
                                              currentScale: currentScale,
                                              isDark: isDark,
                                            ),
                                            _buildFontOptionChip(
                                              label: 'Grande',
                                              scale: 1.2,
                                              currentScale: currentScale,
                                              isDark: isDark,
                                            ),
                                            _buildFontOptionChip(
                                              label: 'Muy Grande',
                                              scale: 1.38,
                                              currentScale: currentScale,
                                              isDark: isDark,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 14),
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? AppColors.darkSurface
                                                : AppColors.softMintBg,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: isDark
                                                  ? const Color(0xFF334155)
                                                  : AppColors.lightSky,
                                            ),
                                          ),
                                          child: Text(
                                            'Vista previa: Así se verán tus citas y rutinas diarias.',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: titleColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Sección 5: Actualizaciones de la App
                        Card(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.system_update_rounded,
                                      color: titleColor,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Actualizaciones de la App',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        color: titleColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Versión instalada: $_installedVersion',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: subtitleColor,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: (_isLoading || _checkingUpdate)
                                      ? null
                                      : _handleCheckUpdates,
                                  icon: _checkingUpdate
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                          ),
                                        )
                                      : const Icon(Icons.refresh_rounded),
                                  label: Text(
                                    _checkingUpdate
                                        ? 'Buscando...'
                                        : 'Buscar actualizaciones',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(
                                      double.infinity,
                                      48,
                                    ),
                                    foregroundColor: titleColor,
                                    side: const BorderSide(
                                      color: AppColors.emeraldGreen,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Sección 6: Cuenta Google Vinculada
                        Card(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Cuenta de acceso vinculada',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: titleColor,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Vincula tu cuenta de Google para entrar con un toque sin perder tus recordatorios.',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: subtitleColor,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(
                                    Icons.g_mobiledata_rounded,
                                    color: AppColors.emeraldGreen,
                                    size: 34,
                                  ),
                                  title: const Text(
                                    'Google',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    isGoogleLinked
                                        ? 'Conectado'
                                        : 'No vinculado',
                                    style: TextStyle(
                                      color: isGoogleLinked
                                          ? AppColors.emeraldGreen
                                          : subtitleColor,
                                    ),
                                  ),
                                  trailing: isGoogleLinked
                                      ? TextButton(
                                          onPressed: _isLoading
                                              ? null
                                              : () => _toggleGoogleProvider(
                                                  isCurrentlyLinked: true,
                                                  totalLinked:
                                                      linkedProviders.length,
                                                ),
                                          child: Text(
                                            'Desvincular',
                                            style: TextStyle(color: iconAccent),
                                          ),
                                        )
                                      : ElevatedButton(
                                          onPressed: _isLoading
                                              ? null
                                              : () => _toggleGoogleProvider(
                                                  isCurrentlyLinked: false,
                                                  totalLinked:
                                                      linkedProviders.length,
                                                ),
                                          style: ElevatedButton.styleFrom(
                                            minimumSize: const Size(100, 40),
                                            backgroundColor: isDark
                                                ? AppColors.darkSurface
                                                : AppColors.lightSky,
                                            foregroundColor: titleColor,
                                            elevation: 0,
                                          ),
                                          child: const Text('Vincular'),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Sección 7: Correo y Contraseña
                        Card(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Seguridad y Credenciales',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: titleColor,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: InputDecoration(
                                    labelText: 'Correo electrónico',
                                    prefixIcon: Icon(
                                      Icons.email_outlined,
                                      color: iconAccent,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton(
                                  onPressed: _isLoading ? null : _changeEmail,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(
                                      double.infinity,
                                      48,
                                    ),
                                    foregroundColor: titleColor,
                                    side: const BorderSide(
                                      color: AppColors.skyBlue,
                                    ),
                                  ),
                                  child: const Text('Actualizar Correo'),
                                ),
                                if (hasPasswordProvider) ...[
                                  const SizedBox(height: 16),
                                  TextField(
                                    controller: _passwordController,
                                    obscureText: true,
                                    decoration: InputDecoration(
                                      labelText: 'Nueva contraseña (mín. 6)',
                                      prefixIcon: Icon(
                                        Icons.lock_reset_rounded,
                                        color: iconAccent,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  OutlinedButton(
                                    onPressed: _isLoading
                                        ? null
                                        : _changePassword,
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(
                                        double.infinity,
                                        48,
                                      ),
                                      foregroundColor: titleColor,
                                      side: const BorderSide(
                                        color: AppColors.skyBlue,
                                      ),
                                    ),
                                    child: const Text('Cambiar Contraseña'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Sección 8: Eliminar cuenta
                        Card(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: BorderSide(
                              color: isDark
                                  ? Colors.red.shade900
                                  : Colors.red.shade200,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.warning_amber_rounded,
                                      color: Colors.red,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Eliminar cuenta',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.red,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Borra permanentemente tu cuenta y todos tus recordatorios asociados.',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: subtitleColor,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: _isLoading
                                      ? null
                                      : () => _confirmAndDeleteAccount(
                                          hasPasswordProvider,
                                        ),
                                  icon: const Icon(
                                    Icons.delete_forever_rounded,
                                    color: Colors.red,
                                  ),
                                  label: const Text('Eliminar mi cuenta'),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(
                                      double.infinity,
                                      48,
                                    ),
                                    foregroundColor: Colors.red,
                                    side: const BorderSide(color: Colors.red),
                                  ),
                                ),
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
                      child: const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFontOptionChip({
    required String label,
    required double scale,
    required double currentScale,
    required bool isDark,
  }) {
    final isSelected = (currentScale - scale).abs() < 0.02;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: isSelected
              ? Colors.white
              : (isDark ? Colors.white : AppColors.primaryBlue),
        ),
      ),
      selected: isSelected,
      selectedColor: AppColors.emeraldGreen,
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSky,
      checkmarkColor: Colors.white,
      onSelected: (_) => FontSizeService().setScale(scale),
    );
  }
}
