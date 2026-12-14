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
  bool _healthExpanded = false;
  bool _credentialsExpanded = false;

  bool _dndAllowed = false;
  bool _batteryUnrestricted = false;
  bool _exactAlarmsAllowed = false;

  String _installedVersion = 'Cargando...';

  static const List<({String version, String date, List<String> items})>
  _changelogHistory = [
    (
      version: 'v1.7.1',
      date: 'Diciembre 2026',
      items: [
        'Interfaz más limpia y sencilla al crear o editar recordatorios.',
        'Nuevo historial de novedades integrado en ajustes.',
        'Ahora puedes crear una contraseña si iniciaste sesión solo con Google.',
        'Textos más claros sin términos técnicos en alarmas y cuenta.',
      ],
    ),
    (
      version: 'v1.7.0',
      date: 'Diciembre 2026',
      items: [
        'Nuevo selector de 4 paletas de colores (Océano, Atardecer, Amatista y Bosque).',
        'Botón rápido en cada tarjeta para marcar listo con un toque.',
        'Indicador diario de rutinas completadas en la pantalla principal.',
      ],
    ),
    (
      version: 'v1.6.3',
      date: 'Diciembre 2026',
      items: [
        'Los botones Marcar listo y Posponer 10 min detienen la alarma al instante.',
        'Instalación y actualización limpia compatible con Google Play Protect.',
        'Control deslizante de volumen máximo para alarmas (70% a 100%).',
      ],
    ),
    (
      version: 'v1.6.0',
      date: 'Noviembre 2026',
      items: [
        'Compatibilidad con modo No Molestar y tonos personalizados.',
        'Modo oscuro y selector de tamaño de letra accesible.',
        'Archivo automático de recordatorios antiguos y tarjeta de próximo aviso.',
      ],
    ),
  ];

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
        if (!dnd || !battery || !exact) {
          _healthExpanded = true;
        }
      });
    }
  }

  Future<void> _openDndPermissionSettings() async {
    await NotificationService().openDndSettings();
  }

  Future<void> _openBatterySettings() async {
    await NotificationService().openBatteryOptimizationSettings();
  }

  void _showChangelogSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppColors.palette;
    final titleColor = isDark ? Colors.white : palette.primary;
    final subtitleColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        minChildSize: 0.45,
        maxChildSize: 0.88,
        builder: (_, scrollController) => Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade400,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: palette.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Historial de Novedades',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: titleColor,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: Icon(Icons.close_rounded, color: subtitleColor),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                controller: scrollController,
                padding: const EdgeInsets.all(20),
                itemCount: _changelogHistory.length,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (_, index) {
                  final entry = _changelogHistory[index];
                  final isLatest = index == 0;
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : palette.softBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isLatest
                            ? palette.accent
                            : (isDark
                                  ? const Color(0xFF334155)
                                  : palette.softTint),
                        width: isLatest ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Text(
                                  entry.version,
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.bold,
                                    color: titleColor,
                                  ),
                                ),
                                if (isLatest) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.accent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'Actual',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              entry.date,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: subtitleColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...entry.items.map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 16,
                                  color: palette.accent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    item,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.9)
                                          : const Color(0xFF1E293B),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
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

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    final palette = AppColors.palette;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontSize: 15)),
        backgroundColor: isError ? palette.primary : palette.accent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleCheckUpdates() async {
    final palette = AppColors.palette;
    setState(() => _checkingUpdate = true);
    try {
      final info = await _updateService.checkForUpdates();
      if (!mounted) return;

      if (!info.hasUpdate) {
        _showSnack('Ya tienes la última versión (v${info.currentVersion}).');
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
                backgroundColor: palette.accent,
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
    final palette = AppColors.palette;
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
                  color: isDark ? Colors.white : palette.primary,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(
                  Icons.photo_library_rounded,
                  color: isDark ? palette.darkPrimary : palette.secondary,
                ),
                title: const Text('Elegir de la Galería'),
                onTap: () {
                  Navigator.pop(context);
                  _pickAndUploadPhoto(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: Icon(Icons.camera_alt_rounded, color: palette.accent),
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

  Future<void> _changeEmail(bool hasPasswordProvider) async {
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
        bool ok = false;
        if (hasPasswordProvider) {
          ok = await _askReauthenticationDialog();
        } else {
          await _authService.reauthenticateWithGoogle();
          ok = true;
        }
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

  Future<void> _linkPassword() async {
    final nuevaPass = _passwordController.text;
    if (nuevaPass.length < 6) {
      _showSnack(
        'La contraseña debe tener al menos 6 caracteres.',
        isError: true,
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      await _authService.linkPasswordToGoogleAccount(nuevaPass);
      _passwordController.clear();
      _showSnack(
        'Contraseña creada. Ahora también puedes entrar con tu correo y contraseña.',
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        try {
          await _authService.reauthenticateWithGoogle();
          await _authService.linkPasswordToGoogleAccount(nuevaPass);
          _passwordController.clear();
          _showSnack(
            'Contraseña creada. Ahora también puedes entrar con tu correo y contraseña.',
          );
        } catch (reauthErr) {
          _showSnack(
            'No se pudo verificar tu cuenta de Google. Intenta de nuevo.',
            isError: true,
          );
        }
      } else if (e.code == 'provider-already-linked') {
        _showSnack('Esta cuenta ya tiene una contraseña vinculada.');
      } else {
        _showSnack(
          'Error al crear contraseña: ${e.message ?? e.code}',
          isError: true,
        );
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
    required AppPalette palette,
    required Color cardColor,
    required Color titleColor,
    required Color subtitleColor,
  }) {
    final checks = [_dndAllowed, _batteryUnrestricted, _exactAlarmsAllowed];
    final pendingCount = checks.where((ok) => !ok).length;
    final allOk = pendingCount == 0;
    final statusColor = allOk ? palette.accent : Colors.orange;

    return Card(
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: statusColor.withValues(alpha: 0.75),
          width: 1.4,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _healthExpanded = !_healthExpanded),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      allOk
                          ? Icons.verified_user_rounded
                          : Icons.health_and_safety_outlined,
                      color: statusColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Salud de Alarmas',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                            color: titleColor,
                          ),
                        ),
                        Text(
                          allOk
                              ? 'Todo listo (toca para probar o ver detalle)'
                              : 'Requiere $pendingCount ${pendingCount == 1 ? "ajuste" : "ajustes"}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!allOk)
                    IconButton(
                      tooltip: 'Verificar de nuevo',
                      visualDensity: VisualDensity.compact,
                      onPressed: _refreshAlarmHealth,
                      icon: Icon(
                        Icons.sync_rounded,
                        color: titleColor,
                        size: 20,
                      ),
                    ),
                  Icon(
                    _healthExpanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: subtitleColor,
                  ),
                ],
              ),
            ),
            if (_healthExpanded) ...[
              const Divider(height: 18),
              _buildHealthRow(
                title: 'Omitir No Molestar',
                subtitle: _dndAllowed
                    ? 'Activo: sonará aunque el teléfono esté en silencio'
                    : 'Toca Activar para permitir sonar en modo silencio',
                isOk: _dndAllowed,
                accentColor: palette.accent,
                titleColor: titleColor,
                subtitleColor: subtitleColor,
                onAction: _dndAllowed ? null : _openDndPermissionSettings,
              ),
              const SizedBox(height: 8),
              _buildHealthRow(
                title: 'Batería sin restricciones',
                subtitle: _batteryUnrestricted
                    ? 'Activo: el teléfono no pausará tus alarmas'
                    : 'Toca Activar para evitar cierres en segundo plano',
                isOk: _batteryUnrestricted,
                accentColor: palette.accent,
                titleColor: titleColor,
                subtitleColor: subtitleColor,
                onAction: _batteryUnrestricted ? null : _openBatterySettings,
              ),
              const SizedBox(height: 8),
              _buildHealthRow(
                title: 'Alarmas puntuales',
                subtitle: _exactAlarmsAllowed
                    ? 'Activo: sonará exactamente a la hora programada'
                    : 'Concede permiso de alarmas puntuales en Ajustes',
                isOk: _exactAlarmsAllowed,
                accentColor: palette.accent,
                titleColor: titleColor,
                subtitleColor: subtitleColor,
                onAction: _exactAlarmsAllowed
                    ? null
                    : () async {
                        await NotificationService().init();
                        await _refreshAlarmHealth();
                      },
              ),
              const SizedBox(height: 12),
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
                        minimumSize: const Size(0, 42),
                        foregroundColor: titleColor,
                        side: BorderSide(color: palette.secondary),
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
                        minimumSize: const Size(0, 42),
                        foregroundColor: titleColor,
                        side: BorderSide(color: palette.accent),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHealthRow({
    required String title,
    required String subtitle,
    required bool isOk,
    required Color accentColor,
    required Color titleColor,
    required Color subtitleColor,
    VoidCallback? onAction,
  }) {
    return Row(
      children: [
        Icon(
          isOk ? Icons.check_circle_rounded : Icons.error_outline_rounded,
          color: isOk ? accentColor : Colors.orange,
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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

  Widget _buildPaletteSelector({
    required bool isDark,
    required AppPalette activePalette,
    required Color titleColor,
    required Color subtitleColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.palette_outlined, color: titleColor),
            const SizedBox(width: 8),
            Text(
              'Paleta de colores',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.bold,
                color: titleColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Activa: ${activePalette.name}',
          style: TextStyle(fontSize: 13, color: subtitleColor),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: AppColorPaletteId.values.map((id) {
            final item = AppColors.palettes[id]!;
            final selected = item.id == activePalette.id;
            return Expanded(
              child: GestureDetector(
                onTap: () => ThemeService().setPalette(id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selected
                        ? (isDark ? AppColors.darkSurface : item.softBg)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? (isDark ? item.darkPrimary : item.primary)
                          : (isDark
                                ? const Color(0xFF334155)
                                : Colors.grey.shade300),
                      width: selected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [item.primary, item.accent],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: item.primary.withValues(alpha: 0.3),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: selected
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 20,
                              )
                            : null,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.name.split(' ').first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: selected
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: titleColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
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
    final palette = AppColors.palette;
    final cardColor = isDark ? AppColors.darkCard : Colors.white;
    final titleColor = isDark ? Colors.white : palette.primary;
    final subtitleColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);
    final iconAccent = isDark ? palette.darkPrimary : palette.secondary;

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
          gradient: isDark ? palette.darkGradient : palette.lightGradient,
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
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Bloque 1: Cabecera compacta de Perfil + Nombre visible
                        Card(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Stack(
                                  children: [
                                    CircleAvatar(
                                      radius: 34,
                                      backgroundColor: isDark
                                          ? AppColors.darkSurface
                                          : palette.softTint,
                                      backgroundImage: _buildAvatarProvider(
                                        photoUrl,
                                      ),
                                      child: photoUrl == null
                                          ? Icon(
                                              Icons.person_rounded,
                                              size: 36,
                                              color: titleColor,
                                            )
                                          : null,
                                    ),
                                    Positioned(
                                      bottom: -2,
                                      right: -2,
                                      child: Material(
                                        color: palette.accent,
                                        shape: const CircleBorder(),
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: _isLoading
                                              ? null
                                              : _showPhotoSourceSheet,
                                          child: const Padding(
                                            padding: EdgeInsets.all(6),
                                            child: Icon(
                                              Icons.camera_alt_rounded,
                                              color: Colors.white,
                                              size: 15,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      TextField(
                                        controller: _nameController,
                                        textCapitalization:
                                            TextCapitalization.words,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          labelText: 'Nombre visible',
                                          prefixIcon: Icon(
                                            Icons.badge_outlined,
                                            color: iconAccent,
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: ElevatedButton(
                                          onPressed: _isLoading
                                              ? null
                                              : _saveName,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: palette.primary,
                                            foregroundColor: Colors.white,
                                            minimumSize: const Size(120, 36),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                            ),
                                          ),
                                          child: const Text(
                                            'Guardar Nombre',
                                            style: TextStyle(fontSize: 13),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Bloque 2: Salud de Alarmas
                        _buildAlarmHealthCard(
                          isDark: isDark,
                          palette: palette,
                          cardColor: cardColor,
                          titleColor: titleColor,
                          subtitleColor: subtitleColor,
                        ),
                        const SizedBox(height: 12),

                        // Bloque 3: Apariencia (Modo Oscuro + Paleta + Tamaño de Letra)
                        Card(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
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
                                      activeThumbColor: palette.accent,
                                      secondary: Icon(
                                        darkEnabled
                                            ? Icons.dark_mode_rounded
                                            : Icons.light_mode_rounded,
                                        color: darkEnabled
                                            ? palette.darkPrimary
                                            : palette.primary,
                                      ),
                                      title: Text(
                                        'Modo oscuro',
                                        style: TextStyle(
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.bold,
                                          color: titleColor,
                                        ),
                                      ),
                                      subtitle: Text(
                                        darkEnabled
                                            ? 'Activado (descansa la vista de noche)'
                                            : 'Desactivado (tema claro)',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: subtitleColor,
                                        ),
                                      ),
                                      onChanged: (val) =>
                                          ThemeService().setDarkMode(val),
                                    );
                                  },
                                ),
                                const Divider(height: 20),
                                _buildPaletteSelector(
                                  isDark: isDark,
                                  activePalette: palette,
                                  titleColor: titleColor,
                                  subtitleColor: subtitleColor,
                                ),
                                const Divider(height: 22),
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
                                                fontSize: 16.5,
                                                fontWeight: FontWeight.bold,
                                                color: titleColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            _buildFontOptionChip(
                                              label: 'Pequeña',
                                              scale: 0.88,
                                              currentScale: currentScale,
                                              isDark: isDark,
                                              palette: palette,
                                            ),
                                            _buildFontOptionChip(
                                              label: 'Normal',
                                              scale: 1.0,
                                              currentScale: currentScale,
                                              isDark: isDark,
                                              palette: palette,
                                            ),
                                            _buildFontOptionChip(
                                              label: 'Grande',
                                              scale: 1.2,
                                              currentScale: currentScale,
                                              isDark: isDark,
                                              palette: palette,
                                            ),
                                            _buildFontOptionChip(
                                              label: 'Muy Grande',
                                              scale: 1.38,
                                              currentScale: currentScale,
                                              isDark: isDark,
                                              palette: palette,
                                            ),
                                          ],
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Bloque 4: Tono y Volumen Máximo de Alarma
                        Card(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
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
                                            fontSize: 16.5,
                                            fontWeight: FontWeight.bold,
                                            color: titleColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.darkSurface
                                            : palette.softBg,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: isDark
                                              ? const Color(0xFF334155)
                                              : palette.softTint,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.volume_up_rounded,
                                            color: palette.accent,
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
                                    const SizedBox(height: 10),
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
                                              minimumSize: const Size(0, 44),
                                              foregroundColor: titleColor,
                                              side: BorderSide(
                                                color: palette.secondary,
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
                                              minimumSize: const Size(0, 44),
                                              foregroundColor: titleColor,
                                              side: BorderSide(
                                                color: palette.accent,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (isCustom) ...[
                                      const SizedBox(height: 4),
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
                                    const Divider(height: 20),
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
                                                  'Volumen máximo de alarma',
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
                                                    color: palette.accent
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
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: palette.accent,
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
                                              activeColor: palette.accent,
                                              label: '$volPercent%',
                                              onChanged: (val) => SoundService()
                                                  .setAlarmVolumePercent(
                                                    val.round(),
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
                        const SizedBox(height: 12),

                        // Bloque 5: Actualizaciones + Novedades + Cuenta y Seguridad colapsable
                        Card(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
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
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Actualizaciones',
                                            style: TextStyle(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.bold,
                                              color: titleColor,
                                            ),
                                          ),
                                          Text(
                                            'Versión $_installedVersion',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: subtitleColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: _showChangelogSheet,
                                      icon: Icon(
                                        Icons.history_rounded,
                                        size: 18,
                                        color: iconAccent,
                                      ),
                                      label: Text(
                                        'Novedades',
                                        style: TextStyle(
                                          color: titleColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    OutlinedButton(
                                      onPressed: (_isLoading || _checkingUpdate)
                                          ? null
                                          : _handleCheckUpdates,
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        foregroundColor: titleColor,
                                        side: BorderSide(color: palette.accent),
                                      ),
                                      child: _checkingUpdate
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Text('Buscar'),
                                    ),
                                  ],
                                ),
                                const Divider(height: 22),
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    Icons.g_mobiledata_rounded,
                                    color: palette.accent,
                                    size: 34,
                                  ),
                                  title: const Text(
                                    'Cuenta de Google',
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
                                          ? palette.accent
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
                                            minimumSize: const Size(96, 38),
                                            backgroundColor: isDark
                                                ? AppColors.darkSurface
                                                : palette.softTint,
                                            foregroundColor: titleColor,
                                            elevation: 0,
                                          ),
                                          child: const Text('Vincular'),
                                        ),
                                ),
                                const Divider(height: 16),
                                InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => setState(
                                    () => _credentialsExpanded =
                                        !_credentialsExpanded,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.lock_person_outlined,
                                          color: iconAccent,
                                          size: 22,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Correo y contraseña',
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.bold,
                                                  color: titleColor,
                                                ),
                                              ),
                                              Text(
                                                _emailController.text.isNotEmpty
                                                    ? _emailController.text
                                                    : 'Toca para editar tus credenciales',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  color: subtitleColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          _credentialsExpanded
                                              ? Icons.expand_less_rounded
                                              : Icons.expand_more_rounded,
                                          color: subtitleColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (_credentialsExpanded) ...[
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _emailController,
                                    keyboardType: TextInputType.emailAddress,
                                    decoration: InputDecoration(
                                      isDense: true,
                                      labelText: 'Correo electrónico',
                                      prefixIcon: Icon(
                                        Icons.email_outlined,
                                        color: iconAccent,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  OutlinedButton(
                                    onPressed: _isLoading
                                        ? null
                                        : () =>
                                              _changeEmail(hasPasswordProvider),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(
                                        double.infinity,
                                        44,
                                      ),
                                      foregroundColor: titleColor,
                                      side: BorderSide(
                                        color: palette.secondary,
                                      ),
                                    ),
                                    child: const Text('Actualizar Correo'),
                                  ),
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _passwordController,
                                    obscureText: true,
                                    decoration: InputDecoration(
                                      isDense: true,
                                      labelText: hasPasswordProvider
                                          ? 'Nueva contraseña (mín. 6)'
                                          : 'Crear contraseña (mín. 6)',
                                      prefixIcon: Icon(
                                        Icons.lock_reset_rounded,
                                        color: iconAccent,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  OutlinedButton(
                                    onPressed: _isLoading
                                        ? null
                                        : (hasPasswordProvider
                                              ? _changePassword
                                              : _linkPassword),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(
                                        double.infinity,
                                        44,
                                      ),
                                      foregroundColor: titleColor,
                                      side: BorderSide(
                                        color: palette.secondary,
                                      ),
                                    ),
                                    child: Text(
                                      hasPasswordProvider
                                          ? 'Cambiar Contraseña'
                                          : 'Crear Contraseña',
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Bloque 6: Zona de peligro (Eliminar cuenta)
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
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  color: Colors.red,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Eliminar cuenta',
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.red,
                                        ),
                                      ),
                                      Text(
                                        'Borra permanentemente todos tus datos',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: subtitleColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: _isLoading
                                      ? null
                                      : () => _confirmAndDeleteAccount(
                                          hasPasswordProvider,
                                        ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.red,
                                  ),
                                  child: const Text(
                                    'Eliminar',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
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
    required AppPalette palette,
  }) {
    final isSelected = (currentScale - scale).abs() < 0.02;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: isSelected
              ? Colors.white
              : (isDark ? Colors.white : palette.primary),
        ),
      ),
      selected: isSelected,
      selectedColor: palette.accent,
      backgroundColor: isDark ? AppColors.darkSurface : palette.softTint,
      checkmarkColor: Colors.white,
      onSelected: (_) => FontSizeService().setScale(scale),
    );
  }
}
