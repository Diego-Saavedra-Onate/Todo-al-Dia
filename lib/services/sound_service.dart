import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SoundService {
  static final SoundService _instance = SoundService._internal();
  factory SoundService() => _instance;
  SoundService._internal();

  static const MethodChannel _channel = MethodChannel(
    'atiempo/ringtone_picker',
  );

  static const String _keyType =
      'notif_sound_type'; // 'default' | 'system' | 'file'
  static const String _keyUri = 'notif_sound_uri';
  static const String _keyName = 'notif_sound_name';
  static const String _keyChannelVersion = 'notif_channel_version';

  final ValueNotifier<String> soundNameNotifier = ValueNotifier<String>(
    'Tono predeterminado del dispositivo',
  );

  String _soundType = 'default';
  String _soundUri = '';
  int _channelVersion = 1;

  String get soundType => _soundType;
  String get soundUri => _soundUri;
  int get channelVersion => _channelVersion;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _soundType = prefs.getString(_keyType) ?? 'default';
    _soundUri = prefs.getString(_keyUri) ?? '';
    _channelVersion = prefs.getInt(_keyChannelVersion) ?? 1;
    soundNameNotifier.value =
        prefs.getString(_keyName) ?? 'Tono predeterminado del dispositivo';

    if (_soundType == 'file' && _soundUri.isNotEmpty) {
      final path = Uri.tryParse(_soundUri)?.toFilePath() ?? _soundUri;
      if (!File(path).existsSync()) {
        await resetToDefault();
      }
    }
  }

  Future<void> _saveSelection({
    required String type,
    required String uri,
    required String name,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    _channelVersion += 1;
    _soundType = type;
    _soundUri = uri;
    soundNameNotifier.value = name;

    await prefs.setString(_keyType, type);
    await prefs.setString(_keyUri, uri);
    await prefs.setString(_keyName, name);
    await prefs.setInt(_keyChannelVersion, _channelVersion);
  }

  /// Abre el selector nativo de tonos del sistema Android
  Future<bool> pickSystemRingtone() async {
    try {
      final Map<dynamic, dynamic>? res = await _channel.invokeMethod(
        'pickSystemRingtone',
        {'existingUri': _soundType == 'system' ? _soundUri : ''},
      );
      if (res == null || res['uri'] == null) return false;

      final uri = res['uri'].toString();
      final title = (res['title'] ?? 'Tono del sistema').toString();
      await _saveSelection(type: 'system', uri: uri, name: title);
      return true;
    } on PlatformException catch (e) {
      debugPrint('Error abriendo selector de tonos: $e');
      rethrow;
    }
  }

  /// Permite adjuntar un archivo de audio descargado (MP3, OGG, WAV, M4A)
  Future<bool> pickCustomAudioFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return false;

    final picked = result.files.single;
    if (picked.path == null) return false;

    final appDir = await getApplicationDocumentsDirectory();
    final tonesDir = Directory('${appDir.path}/custom_tones');
    if (!tonesDir.existsSync()) {
      tonesDir.createSync(recursive: true);
    }

    // Limpiar tonos anteriores copiados para no acumular espacio
    for (final entity in tonesDir.listSync()) {
      if (entity is File) {
        try {
          entity.deleteSync();
        } catch (_) {}
      }
    }

    final safeName = picked.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final destFile = File(
      '${tonesDir.path}/${DateTime.now().millisecondsSinceEpoch}_$safeName',
    );
    await File(picked.path!).copy(destFile.path);

    await _saveSelection(
      type: 'file',
      uri: Uri.file(destFile.path).toString(),
      name: picked.name,
    );
    return true;
  }

  Future<void> resetToDefault() async {
    await _saveSelection(
      type: 'default',
      uri: '',
      name: 'Tono predeterminado del dispositivo',
    );
  }
}
