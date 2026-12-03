import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:atiempo/models/reminder_model.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;

    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('America/Santiago'));

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const initSettings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(settings: initSettings);

    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidImpl?.requestNotificationsPermission();
    await androidImpl?.requestExactAlarmsPermission();

    _initialized = true;
  }

  int _notificationIdFromString(String reminderId) {
    return reminderId.hashCode & 0x7FFFFFFF;
  }

  Future<void> scheduleReminderNotification(ReminderModel reminder) async {
    if (reminder.id.isEmpty) return;
    if (!reminder.esDiario && reminder.completado) return;
    await init();

    const androidDetails = AndroidNotificationDetails(
      'atiempo_recordatorios_channel',
      'Recordatorios TodoAlDia',
      channelDescription:
          'Avisos de rutinas diarias, citas médicas, pagos y eventos',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    const details = NotificationDetails(android: androidDetails);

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
      if (scheduled.isBefore(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      final bodyText = reminder.descripcion.isNotEmpty
          ? 'Rutina diaria: ${reminder.descripcion}'
          : 'Recordatorio diario programado';

      await _plugin.zonedSchedule(
        id: _notificationIdFromString(reminder.id),
        title: '🔄 ${reminder.titulo}',
        body: bodyText,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
      return;
    }

    final scheduledDate = reminder.fechaHora.subtract(
      Duration(minutes: reminder.minutosAnticipacion),
    );

    if (scheduledDate.isBefore(DateTime.now())) {
      debugPrint('La hora de aviso ya pasó para: ${reminder.titulo}');
      return;
    }

    final tzScheduled = tz.TZDateTime.from(scheduledDate, tz.local);

    final String bodyText = reminder.descripcion.isNotEmpty
        ? '${reminder.categoria.label}: ${reminder.descripcion}'
        : 'Recordatorio de ${reminder.categoria.label}';

    await _plugin.zonedSchedule(
      id: _notificationIdFromString(reminder.id),
      title: '⏰ ${reminder.titulo}',
      body: bodyText,
      scheduledDate: tzScheduled,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  Future<void> cancelReminderNotification(String reminderId) async {
    await init();
    await _plugin.cancel(id: _notificationIdFromString(reminderId));
  }
}
