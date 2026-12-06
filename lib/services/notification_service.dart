import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:atiempo/models/reminder_model.dart';
import 'package:atiempo/services/sound_service.dart';

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) async {
  await NotificationService().handleNotificationAction(
    response,
    fromBackground: true,
  );
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static const MethodChannel _platformChannel = MethodChannel(
    'atiempo/ringtone_picker',
  );

  static const String actionDone = 'action_done';
  static const String actionSnooze10 = 'action_snooze_10';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _tzInitialized = false;

  static const List<int> _insistentRepeatOffsets = [1, 5, 10, 15];

  void _ensureTimeZones() {
    if (_tzInitialized) return;
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('America/Santiago'));
    _tzInitialized = true;
  }

  /// Inicialización ligera segura tanto en primer plano como en isolate de segundo plano
  Future<void> _ensurePluginReady({bool requestPermissions = false}) async {
    _ensureTimeZones();
    if (!_initialized) {
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/launcher_icon',
      );
      const initSettings = InitializationSettings(android: androidSettings);

      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: handleNotificationAction,
        onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      );
      _initialized = true;
    }

    if (requestPermissions) {
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidImpl?.requestNotificationsPermission();
      await androidImpl?.requestExactAlarmsPermission();
    }
  }

  Future<void> init() async {
    await _ensurePluginReady(requestPermissions: true);

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      final response = launchDetails!.notificationResponse;
      if (response != null) {
        await handleNotificationAction(response);
      }
    }
  }

  Future<bool> isDndBypassAllowed() async {
    try {
      final bool? granted = await _platformChannel.invokeMethod(
        'isDndAccessGranted',
      );
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openDndSettings() async {
    try {
      await _platformChannel.invokeMethod('openDndSettings');
    } catch (e) {
      debugPrint('Error abriendo ajustes de No Molestar: $e');
    }
  }

  Future<bool> isBatteryOptimizationIgnored() async {
    try {
      final bool? granted = await _platformChannel.invokeMethod(
        'isBatteryOptimizationIgnored',
      );
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openBatteryOptimizationSettings() async {
    try {
      await _platformChannel.invokeMethod('openBatteryOptimizationSettings');
    } catch (e) {
      debugPrint('Error abriendo optimización de batería: $e');
    }
  }

  Future<bool> canScheduleExactAlarms() async {
    await _ensurePluginReady();
    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await androidImpl?.canScheduleExactNotifications() ?? false;
  }

  Future<void> boostVolumeNow({int durationMs = 20000}) async {
    try {
      final percent = SoundService().alarmVolumePercent;
      await _platformChannel.invokeMethod('boostVolumeNow', {
        'percent': percent,
        'durationMs': durationMs,
      });
    } catch (_) {}
  }

  Future<void> restoreVolumeNow() async {
    try {
      await _platformChannel.invokeMethod('restoreVolumeNow');
    } catch (_) {}
  }

  Future<void> _scheduleVolumeBoost({
    required String key,
    required DateTime triggerAt,
  }) async {
    try {
      final percent = SoundService().alarmVolumePercent;
      await _platformChannel.invokeMethod('scheduleNativeVolumeBoost', {
        'triggerAtMillis': triggerAt.millisecondsSinceEpoch,
        'percent': percent,
        'requestCode': _notificationIdFromString('vol_$key'),
      });
    } catch (_) {}
  }

  Future<void> _cancelVolumeBoost(String key) async {
    try {
      await _platformChannel.invokeMethod('cancelNativeVolumeBoost', {
        'requestCode': _notificationIdFromString('vol_$key'),
      });
    } catch (_) {}
  }

  String _encodePayload({
    required String id,
    required String title,
    required String body,
    required bool insistent,
    required bool isDaily,
    bool isTest = false,
  }) {
    return jsonEncode({
      'id': id,
      'title': title,
      'body': body,
      'insistent': insistent,
      'isDaily': isDaily,
      'isTest': isTest,
    });
  }

  Map<String, dynamic> _decodePayload(String? rawPayload) {
    if (rawPayload == null || rawPayload.isEmpty) return {};
    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      return {'id': rawPayload};
    }
    return {};
  }

  Future<void> handleNotificationAction(
    NotificationResponse response, {
    bool fromBackground = false,
  }) async {
    // 1. Inicializar plugin y zonas horarias primero (indispensable en isolate background)
    await _ensurePluginReady(requestPermissions: false);

    if (!fromBackground) {
      await restoreVolumeNow();
    }

    final data = _decodePayload(response.payload);
    final String reminderId = (data['id'] ?? '').toString();
    final bool isTest = data['isTest'] == true;

    // 2. Cancelar de inmediato la notificación tocada y todas sus repeticiones
    if (response.id != null) {
      await _plugin.cancel(id: response.id!);
    }

    if (reminderId.isEmpty) return;

    await _plugin.cancel(id: _notificationIdFromString(reminderId));
    await _plugin.cancel(id: _notificationIdFromString('${reminderId}_snooze'));
    for (int i = 0; i < _insistentRepeatOffsets.length; i++) {
      await _plugin.cancel(
        id: _notificationIdFromString('${reminderId}_rep_$i'),
      );
    }

    if (!fromBackground) {
      await _cancelVolumeBoost(reminderId);
      await _cancelVolumeBoost('${reminderId}_snooze');
      for (int i = 0; i < _insistentRepeatOffsets.length; i++) {
        await _cancelVolumeBoost('${reminderId}_rep_$i');
      }
    }

    // 3. Ejecutar la acción seleccionada
    if (response.actionId == actionSnooze10) {
      await _scheduleSnooze10(
        reminderId: reminderId,
        title: (data['title'] ?? 'Recordatorio pospuesto').toString(),
        body: (data['body'] ?? 'Aviso pospuesto 10 minutos').toString(),
        insistent: data['insistent'] == true,
        isDaily: data['isDaily'] == true,
        isTest: isTest,
        fromBackground: fromBackground,
      );
      return;
    }

    if (response.actionId == actionDone && !isTest) {
      await _completeReminderInFirestore(
        reminderId: reminderId,
        isDaily: data['isDaily'] == true,
      );
    }
  }

  Future<void> _completeReminderInFirestore({
    required String reminderId,
    required bool isDaily,
  }) async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      final docRef = FirebaseFirestore.instance
          .collection('reminders')
          .doc(reminderId);
      if (isDaily) {
        await docRef.update({
          'ultimaFechaCompletado': ReminderModel.todayKey(),
        });
      } else {
        await docRef.update({'completado': true});
      }
    } catch (e) {
      debugPrint('Error marcando listo desde notificación: $e');
    }
  }

  Future<void> _scheduleSnooze10({
    required String reminderId,
    required String title,
    required String body,
    required bool insistent,
    required bool isDaily,
    bool isTest = false,
    bool fromBackground = false,
  }) async {
    await _ensurePluginReady(requestPermissions: false);
    final snoozeTime = tz.TZDateTime.now(
      tz.local,
    ).add(const Duration(minutes: 10));
    final details = _buildNotificationDetails(insistent);

    final bool exact = await canScheduleExactAlarms();

    if (insistent && !fromBackground) {
      await _scheduleVolumeBoost(
        key: '${reminderId}_snooze',
        triggerAt: snoozeTime,
      );
    }

    await _plugin.zonedSchedule(
      id: _notificationIdFromString('${reminderId}_snooze'),
      title: insistent ? '🚨 (Pospuesto) $title' : '⏰ (Pospuesto) $title',
      body: body,
      scheduledDate: snoozeTime,
      notificationDetails: details,
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: _encodePayload(
        id: reminderId,
        title: title,
        body: body,
        insistent: insistent,
        isDaily: isDaily,
        isTest: isTest,
      ),
    );
  }

  int _notificationIdFromString(String key) {
    int hash = 0x811c9dc5;
    for (int i = 0; i < key.length; i++) {
      hash ^= key.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7FFFFFFF;
    }
    return hash == 0 ? 1 : hash;
  }

  List<AndroidNotificationAction> _buildNotificationActions() {
    return const [
      AndroidNotificationAction(
        actionDone,
        '✓ Marcar listo',
        showsUserInterface: false,
        cancelNotification: true,
      ),
      AndroidNotificationAction(
        actionSnooze10,
        '⏰ Posponer 10 min',
        showsUserInterface: false,
        cancelNotification: true,
      ),
    ];
  }

  NotificationDetails _buildNotificationDetails(bool esInsistente) {
    final soundSvc = SoundService();
    final int ver = soundSvc.channelVersion;
    final AndroidNotificationSound? customSound =
        (soundSvc.soundType != 'default' && soundSvc.soundUri.isNotEmpty)
        ? UriAndroidNotificationSound(soundSvc.soundUri)
        : null;

    final actions = _buildNotificationActions();

    if (esInsistente) {
      final insistentAndroidDetails = AndroidNotificationDetails(
        'atiempo_alarmas_v6_s$ver',
        'Alarmas Importantes TodoAlDia',
        channelDescription:
            'Avisos insistentes tipo alarma para medicamentos y citas médicas',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        channelBypassDnd: true,
        playSound: true,
        sound: customSound,
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 800, 400, 800, 400, 1000]),
        additionalFlags: Int32List.fromList([4]),
        timeoutAfter: 20000,
        fullScreenIntent: true,
        actions: actions,
      );
      return NotificationDetails(android: insistentAndroidDetails);
    }

    final normalAndroidDetails = AndroidNotificationDetails(
      'atiempo_recordatorios_v6_s$ver',
      'Recordatorios TodoAlDia',
      channelDescription:
          'Avisos de rutinas diarias, citas médicas, pagos y eventos',
      importance: Importance.max,
      priority: Priority.max,
      channelBypassDnd: true,
      playSound: true,
      sound: customSound,
      enableVibration: true,
      actions: actions,
    );
    return NotificationDetails(android: normalAndroidDetails);
  }

  Future<String> testNotificationNow({required bool insistent}) async {
    await _ensurePluginReady(requestPermissions: true);
    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    final notifEnabled = await androidImpl?.areNotificationsEnabled() ?? false;
    final exactEnabled =
        await androidImpl?.canScheduleExactNotifications() ?? false;
    final dndEnabled = await isDndBypassAllowed();

    final String testKey = insistent ? 'test_insistent' : 'test_normal';
    final int testId = _notificationIdFromString(testKey);

    await _plugin.cancel(id: testId);
    await cancelInsistentRepetitions(testKey);

    if (insistent) {
      await boostVolumeNow(durationMs: 20000);
    }

    final title = insistent
        ? '🚨 Prueba de Alarma (${SoundService().alarmVolumePercent}%)'
        : '🔔 Prueba de Notificación';
    final body = insistent
        ? 'Prueba los botones "Marcar listo" o "Posponer 10 min" aquí abajo.'
        : 'Notificación normal funcionando correctamente.';

    await _plugin.show(
      id: testId,
      title: title,
      body: body,
      notificationDetails: _buildNotificationDetails(insistent),
      payload: _encodePayload(
        id: testKey,
        title: title,
        body: body,
        insistent: insistent,
        isDaily: false,
        isTest: true,
      ),
    );

    return 'Notif: ${notifEnabled ? "SÍ" : "NO"} | Exactas: ${exactEnabled ? "SÍ" : "NO"} | No Molestar: ${dndEnabled ? "SÍ" : "NO"}';
  }

  Future<void> scheduleReminderNotification(ReminderModel reminder) async {
    if (reminder.id.isEmpty) return;
    if (!reminder.esDiario && reminder.completado) return;
    await _ensurePluginReady();

    await cancelReminderNotification(reminder.id);

    final bool useAlarm = reminder.esInsistente;
    final details = _buildNotificationDetails(useAlarm);
    final bool exact = await canScheduleExactAlarms();

    final AndroidScheduleMode scheduleMode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    if (reminder.esDiario) {
      final now = tz.TZDateTime.now(tz.local);
      final targetTime = reminder.fechaHora.subtract(
        Duration(minutes: reminder.minutosAnticipacion),
      );
      var scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        targetTime.hour,
        targetTime.minute,
      );
      if (!scheduled.isAfter(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      final bodyText = reminder.descripcion.isNotEmpty
          ? 'Rutina diaria: ${reminder.descripcion}'
          : 'Recordatorio diario programado';

      final payloadStr = _encodePayload(
        id: reminder.id,
        title: reminder.titulo,
        body: bodyText,
        insistent: useAlarm,
        isDaily: true,
      );

      if (useAlarm) {
        await _scheduleVolumeBoost(key: reminder.id, triggerAt: scheduled);
      }

      await _plugin.zonedSchedule(
        id: _notificationIdFromString(reminder.id),
        title: useAlarm ? '🚨 ${reminder.titulo}' : '🔄 ${reminder.titulo}',
        body: bodyText,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: scheduleMode,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: payloadStr,
      );

      if (useAlarm) {
        for (int i = 0; i < _insistentRepeatOffsets.length; i++) {
          final offset = _insistentRepeatOffsets[i];
          final repeatDate = scheduled.add(Duration(minutes: offset));
          await _scheduleVolumeBoost(
            key: '${reminder.id}_rep_$i',
            triggerAt: repeatDate,
          );
          await _plugin.zonedSchedule(
            id: _notificationIdFromString('${reminder.id}_rep_$i'),
            title: '🚨 Recordatorio pendiente: ${reminder.titulo}',
            body: '$bodyText (Aviso +$offset min)',
            scheduledDate: repeatDate,
            notificationDetails: details,
            androidScheduleMode: scheduleMode,
            matchDateTimeComponents: DateTimeComponents.time,
            payload: payloadStr,
          );
        }
      }
      return;
    }

    final scheduledDate = reminder.fechaHora.subtract(
      Duration(minutes: reminder.minutosAnticipacion),
    );

    if (!scheduledDate.isAfter(DateTime.now())) {
      debugPrint('La hora de aviso ya pasó para: ${reminder.titulo}');
      return;
    }

    final tzScheduled = tz.TZDateTime.from(scheduledDate, tz.local);

    final String bodyText = reminder.descripcion.isNotEmpty
        ? '${reminder.categoria.label}: ${reminder.descripcion}'
        : 'Recordatorio de ${reminder.categoria.label}';

    final payloadStr = _encodePayload(
      id: reminder.id,
      title: reminder.titulo,
      body: bodyText,
      insistent: useAlarm,
      isDaily: false,
    );

    if (useAlarm) {
      await _scheduleVolumeBoost(key: reminder.id, triggerAt: tzScheduled);
    }

    await _plugin.zonedSchedule(
      id: _notificationIdFromString(reminder.id),
      title: useAlarm ? '🚨 ${reminder.titulo}' : '⏰ ${reminder.titulo}',
      body: bodyText,
      scheduledDate: tzScheduled,
      notificationDetails: details,
      androidScheduleMode: scheduleMode,
      payload: payloadStr,
    );

    if (useAlarm) {
      for (int i = 0; i < _insistentRepeatOffsets.length; i++) {
        final offset = _insistentRepeatOffsets[i];
        final repeatDate = tzScheduled.add(Duration(minutes: offset));
        await _scheduleVolumeBoost(
          key: '${reminder.id}_rep_$i',
          triggerAt: repeatDate,
        );
        await _plugin.zonedSchedule(
          id: _notificationIdFromString('${reminder.id}_rep_$i'),
          title: '🚨 No olvides: ${reminder.titulo}',
          body: '$bodyText (Repetición +$offset min)',
          scheduledDate: repeatDate,
          notificationDetails: details,
          androidScheduleMode: scheduleMode,
          payload: payloadStr,
        );
      }
    }
  }

  Future<void> cancelInsistentRepetitions(String reminderId) async {
    await _ensurePluginReady();
    await _plugin.cancel(id: _notificationIdFromString('${reminderId}_snooze'));
    await _cancelVolumeBoost('${reminderId}_snooze');
    for (int i = 0; i < _insistentRepeatOffsets.length; i++) {
      await _plugin.cancel(
        id: _notificationIdFromString('${reminderId}_rep_$i'),
      );
      await _cancelVolumeBoost('${reminderId}_rep_$i');
    }
  }

  Future<void> cancelReminderNotification(String reminderId) async {
    await _ensurePluginReady();
    await _plugin.cancel(id: _notificationIdFromString(reminderId));
    await _cancelVolumeBoost(reminderId);
    await cancelInsistentRepetitions(reminderId);
  }
}
