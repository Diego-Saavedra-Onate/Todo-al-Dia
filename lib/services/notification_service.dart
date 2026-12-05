import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:atiempo/models/reminder_model.dart';
import 'package:atiempo/services/sound_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  static const List<int> _insistentRepeatOffsets = [1, 5, 10, 15];

  Future<void> init() async {
    if (_initialized) return;

    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('America/Santiago'));

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/launcher_icon',
    );

    const initSettings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      final response = launchDetails!.notificationResponse;
      if (response != null) {
        await _onNotificationTap(response);
      }
    }

    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidImpl?.requestNotificationsPermission();
    await androidImpl?.requestExactAlarmsPermission();

    _initialized = true;
  }

  Future<void> _onNotificationTap(NotificationResponse response) async {
    final reminderId = response.payload;
    if (reminderId == null || reminderId.isEmpty) return;
    await cancelInsistentRepetitions(reminderId);
  }

  /// Hash determinista FNV-1a de 32 bits (estable en compilaciones release)
  int _notificationIdFromString(String key) {
    int hash = 0x811c9dc5;
    for (int i = 0; i < key.length; i++) {
      hash ^= key.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7FFFFFFF;
    }
    return hash == 0 ? 1 : hash;
  }

  NotificationDetails _buildNotificationDetails(bool esInsistente) {
    final soundSvc = SoundService();
    final int ver = soundSvc.channelVersion;
    final AndroidNotificationSound? customSound =
        (soundSvc.soundType != 'default' && soundSvc.soundUri.isNotEmpty)
        ? UriAndroidNotificationSound(soundSvc.soundUri)
        : null;

    if (esInsistente) {
      final insistentAndroidDetails = AndroidNotificationDetails(
        'atiempo_alarmas_v2_s$ver',
        'Alarmas Importantes TodoAlDia',
        channelDescription:
            'Avisos insistentes tipo alarma para medicamentos y citas médicas',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        playSound: true,
        sound: customSound,
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 800, 400, 800, 400, 1000]),
        additionalFlags: Int32List.fromList([4]),
        timeoutAfter: 15000,
        fullScreenIntent: true,
      );
      return NotificationDetails(android: insistentAndroidDetails);
    }

    final normalAndroidDetails = AndroidNotificationDetails(
      'atiempo_recordatorios_v2_s$ver',
      'Recordatorios TodoAlDia',
      channelDescription:
          'Avisos de rutinas diarias, citas médicas, pagos y eventos',
      importance: Importance.max,
      priority: Priority.max,
      playSound: true,
      sound: customSound,
      enableVibration: true,
    );
    return NotificationDetails(android: normalAndroidDetails);
  }

  /// Verifica permisos reales en Android y dispara un aviso inmediato
  Future<String> testNotificationNow({required bool insistent}) async {
    await init();
    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    await androidImpl?.requestNotificationsPermission();
    await androidImpl?.requestExactAlarmsPermission();

    final notifEnabled = await androidImpl?.areNotificationsEnabled() ?? false;
    final exactEnabled =
        await androidImpl?.canScheduleExactNotifications() ?? false;

    await _plugin.show(
      id: insistent ? 999991 : 999992,
      title: insistent
          ? '🚨 Prueba de Alarma (15s)'
          : '🔔 Prueba de Notificación',
      body: insistent
          ? 'Sonando como alarma durante 15 segundos.'
          : 'Notificación normal funcionando correctamente.',
      notificationDetails: _buildNotificationDetails(insistent),
    );

    final pending = await _plugin.pendingNotificationRequests();
    return 'Notificaciones: ${notifEnabled ? "SÍ" : "NO"} | Alarmas exactas: ${exactEnabled ? "SÍ" : "NO"} | Pendientes: ${pending.length}';
  }

  Future<void> scheduleReminderNotification(ReminderModel reminder) async {
    if (reminder.id.isEmpty) return;
    if (!reminder.esDiario && reminder.completado) return;
    await init();

    await cancelReminderNotification(reminder.id);

    final bool useAlarm = reminder.esInsistente;
    final details = _buildNotificationDetails(useAlarm);

    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final bool canScheduleExact =
        await androidImpl?.canScheduleExactNotifications() ?? true;

    final AndroidScheduleMode scheduleMode = canScheduleExact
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

      await _plugin.zonedSchedule(
        id: _notificationIdFromString(reminder.id),
        title: useAlarm ? '🚨 ${reminder.titulo}' : '🔄 ${reminder.titulo}',
        body: bodyText,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: scheduleMode,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: reminder.id,
      );

      if (useAlarm) {
        for (int i = 0; i < _insistentRepeatOffsets.length; i++) {
          final offset = _insistentRepeatOffsets[i];
          final repeatDate = scheduled.add(Duration(minutes: offset));
          await _plugin.zonedSchedule(
            id: _notificationIdFromString('${reminder.id}_rep_$i'),
            title: '🚨 Recordatorio pendiente: ${reminder.titulo}',
            body: '$bodyText (Aviso +$offset min)',
            scheduledDate: repeatDate,
            notificationDetails: details,
            androidScheduleMode: scheduleMode,
            matchDateTimeComponents: DateTimeComponents.time,
            payload: reminder.id,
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

    await _plugin.zonedSchedule(
      id: _notificationIdFromString(reminder.id),
      title: useAlarm ? '🚨 ${reminder.titulo}' : '⏰ ${reminder.titulo}',
      body: bodyText,
      scheduledDate: tzScheduled,
      notificationDetails: details,
      androidScheduleMode: scheduleMode,
      payload: reminder.id,
    );

    if (useAlarm) {
      for (int i = 0; i < _insistentRepeatOffsets.length; i++) {
        final offset = _insistentRepeatOffsets[i];
        final repeatDate = tzScheduled.add(Duration(minutes: offset));
        await _plugin.zonedSchedule(
          id: _notificationIdFromString('${reminder.id}_rep_$i'),
          title: '🚨 No olvides: ${reminder.titulo}',
          body: '$bodyText (Repetición +$offset min)',
          scheduledDate: repeatDate,
          notificationDetails: details,
          androidScheduleMode: scheduleMode,
          payload: reminder.id,
        );
      }
    }
  }

  Future<void> cancelInsistentRepetitions(String reminderId) async {
    for (int i = 0; i < _insistentRepeatOffsets.length; i++) {
      await _plugin.cancel(
        id: _notificationIdFromString('${reminderId}_rep_$i'),
      );
    }
  }

  Future<void> cancelReminderNotification(String reminderId) async {
    await init();
    await _plugin.cancel(id: _notificationIdFromString(reminderId));
    await cancelInsistentRepetitions(reminderId);
  }
}
