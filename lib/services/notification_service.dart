import 'dart:typed_data';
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

  // Intervalos en minutos para insistir si no se ha marcado como completado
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

    // Capturar si la app fue abierta desde una notificación cuando estaba cerrada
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

  int _notificationIdFromString(String key) {
    return key.hashCode & 0x7FFFFFFF;
  }

  NotificationDetails _buildNotificationDetails(bool esInsistente) {
    if (esInsistente) {
      final insistentAndroidDetails = AndroidNotificationDetails(
        'atiempo_alarmas_insistentes_channel',
        'Alarmas Importantes TodoAlDia',
        channelDescription:
            'Avisos insistentes tipo alarma para medicamentos, insulina y citas médicas',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        playSound: true,
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 800, 400, 800, 400, 1000]),
        // Flag nativo FLAG_INSISTENT (4): repite el sonido durante máximo 15 segundos
        additionalFlags: Int32List.fromList([4]),
        timeoutAfter: 15000,
        fullScreenIntent: true,
      );
      return NotificationDetails(android: insistentAndroidDetails);
    }

    const normalAndroidDetails = AndroidNotificationDetails(
      'atiempo_recordatorios_channel',
      'Recordatorios TodoAlDia',
      channelDescription:
          'Avisos de rutinas diarias, citas médicas, pagos y eventos',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );
    return const NotificationDetails(android: normalAndroidDetails);
  }

  Future<void> scheduleReminderNotification(ReminderModel reminder) async {
    if (reminder.id.isEmpty) return;
    if (!reminder.esDiario && reminder.completado) return;
    await init();

    // Limpiar cualquier repetición previa antes de reprogramar
    await cancelReminderNotification(reminder.id);

    final bool useAlarm = reminder.esInsistente;
    final details = _buildNotificationDetails(useAlarm);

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
        title: useAlarm ? '🚨 ${reminder.titulo}' : '🔄 ${reminder.titulo}',
        body: bodyText,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: reminder.id,
      );

      // Repeticiones diarias de respaldo (+1, +5, +10, +15 min, máx 15s c/u)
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
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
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

    if (scheduledDate.isBefore(DateTime.now())) {
      debugPrint('La hora de aviso ya pasó para: ${reminder.titulo}');
      return;
    }

    final tzScheduled = tz.TZDateTime.from(scheduledDate, tz.local);

    final String bodyText = reminder.descripcion.isNotEmpty
        ? '${reminder.categoria.label}:${reminder.descripcion}'
        : 'Recordatorio de ${reminder.categoria.label}';

    await _plugin.zonedSchedule(
      id: _notificationIdFromString(reminder.id),
      title: useAlarm ? '🚨 ${reminder.titulo}' : '⏰${reminder.titulo}',
      body: bodyText,
      scheduledDate: tzScheduled,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      payload: reminder.id,
    );

    // Repeticiones escalonadas (+1, +5, +10, +15 min, máx 15s c/u)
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
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: reminder.id,
        );
      }
    }
  }

  /// Cancela únicamente las repeticiones (+1, +5, +10, +15 min) sin borrar la alarma base
  Future<void> cancelInsistentRepetitions(String reminderId) async {
    for (int i = 0; i < _insistentRepeatOffsets.length; i++) {
      await _plugin.cancel(
        id: _notificationIdFromString('${reminderId}_rep_$i'),
      );
    }
  }

  /// Cancela tanto la notificación principal como todas sus repeticiones
  Future<void> cancelReminderNotification(String reminderId) async {
    await init();
    await _plugin.cancel(id: _notificationIdFromString(reminderId));
    await cancelInsistentRepetitions(reminderId);
  }
}
