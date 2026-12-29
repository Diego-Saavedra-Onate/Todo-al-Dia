import 'package:atiempo/services/notification_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import 'package:atiempo/models/reminder_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> syncUserProfile(User firebaseUser, {String? customName}) async {
    final userRef = _db.collection('users').doc(firebaseUser.uid);
    final doc = await userRef.get();

    final proveedores = firebaseUser.providerData
        .map((info) => info.providerId)
        .toList();

    final String? providerName = firebaseUser.providerData
        .map((p) => p.displayName)
        .firstWhere(
          (n) => n != null && n.trim().isNotEmpty,
          orElse: () => null,
        );

    final String resolvedName =
        (customName != null && customName.trim().isNotEmpty)
        ? customName.trim()
        : (firebaseUser.displayName != null &&
              firebaseUser.displayName!.trim().isNotEmpty)
        ? firebaseUser.displayName!.trim()
        : (providerName?.trim() ?? 'Usuario');

    if (!doc.exists) {
      final newUser = UserModel(
        uid: firebaseUser.uid,
        nombre: resolvedName,
        email: firebaseUser.email ?? '',
        photoUrl: firebaseUser.photoURL,
        proveedoresVinculados: proveedores,
        creadoEn: DateTime.now(),
      );
      await userRef.set(newUser.toMap());
    } else {
      final currentStoredName = doc.data()?['nombre'] as String?;
      final bool shouldReplaceName =
          (currentStoredName == null ||
              currentStoredName.trim().isEmpty ||
              currentStoredName == 'Usuario') &&
          resolvedName != 'Usuario';

      await userRef.update({
        if (shouldReplaceName) 'nombre': resolvedName,
        'email': firebaseUser.email ?? doc.data()?['email'],
        'proveedoresVinculados': proveedores,
        if (firebaseUser.photoURL != null && doc.data()?['photoUrl'] == null)
          'photoUrl': firebaseUser.photoURL,
      });
    }
  }

  Stream<UserModel?> streamUserProfile(String uid) {
    return _db.collection('users').doc(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserModel.fromFirestore(doc);
    });
  }

  Future<void> updateUserFields(String uid, Map<String, dynamic> fields) async {
    await _db.collection('users').doc(uid).set(fields, SetOptions(merge: true));
  }

  final NotificationService _notificationService = NotificationService();

  // Crear nuevo recordatorio y programar notificación local
  Future<String> createReminder(ReminderModel reminder) async {
    final docRef = await _db.collection('reminders').add(reminder.toMap());
    final savedReminder = ReminderModel(
      id: docRef.id,
      userId: reminder.userId,
      titulo: reminder.titulo,
      descripcion: reminder.descripcion,
      categoria: reminder.categoria,
      fechaHora: reminder.fechaHora,
      minutosAnticipacion: reminder.minutosAnticipacion,
      completado: false,
      esDiario: reminder.esDiario,
      esInsistente: reminder.esInsistente,
    );
    await _notificationService.scheduleReminderNotification(savedReminder);
    return docRef.id;
  }

  // Escuchar recordatorios del usuario ordenados por fecha (sin requerir índice compuesto)
  Stream<List<ReminderModel>> streamUserReminders(String uid) {
    return _db
        .collection('reminders')
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map((snap) {
          final list = snap.docs
              .map((doc) => ReminderModel.fromFirestore(doc))
              .toList();
          list.sort((a, b) => a.fechaHora.compareTo(b.fechaHora));
          return list;
        });
  }

  // Activar o desactivar la alarma insistente de un recordatorio
  Future<void> toggleReminderInsistent(ReminderModel reminder) async {
    final nuevoEstado = !reminder.esInsistente;
    await _db.collection('reminders').doc(reminder.id).update({
      'esInsistente': nuevoEstado,
    });
    final updated = ReminderModel(
      id: reminder.id,
      userId: reminder.userId,
      titulo: reminder.titulo,
      descripcion: reminder.descripcion,
      categoria: reminder.categoria,
      fechaHora: reminder.fechaHora,
      minutosAnticipacion: reminder.minutosAnticipacion,
      completado: reminder.completado,
      esDiario: reminder.esDiario,
      esInsistente: nuevoEstado,
      ultimaFechaCompletado: reminder.ultimaFechaCompletado,
    );
    await _notificationService.scheduleReminderNotification(updated);
  }

  // Marcar como completado o pendiente (soporta reinicio diario)
  Future<void> toggleReminderCompleted(
    ReminderModel reminder,
    bool isCompleted,
  ) async {
    if (reminder.esDiario) {
      await _db.collection('reminders').doc(reminder.id).update({
        'ultimaFechaCompletado': isCompleted ? ReminderModel.todayKey() : null,
      });
      if (isCompleted) {
        await _notificationService.cancelInsistentRepetitions(reminder.id);
      }
      return;
    }

    await _db.collection('reminders').doc(reminder.id).update({
      'completado': isCompleted,
    });
    if (isCompleted) {
      await _notificationService.cancelReminderNotification(reminder.id);
    } else {
      final reactivated = ReminderModel(
        id: reminder.id,
        userId: reminder.userId,
        titulo: reminder.titulo,
        descripcion: reminder.descripcion,
        categoria: reminder.categoria,
        fechaHora: reminder.fechaHora,
        minutosAnticipacion: reminder.minutosAnticipacion,
        completado: false,
        esDiario: false,
        esInsistente: reminder.esInsistente,
      );
      await _notificationService.scheduleReminderNotification(reactivated);
    }
  }

  // Marcar como completado directamente desde el botón de la notificación
  Future<void> markReminderCompletedById(String reminderId) async {
    if (reminderId.isEmpty) return;
    final docRef = _db.collection('reminders').doc(reminderId);
    final doc = await docRef.get();
    if (!doc.exists) return;

    final data = doc.data() ?? {};
    final bool esDiario = data['esDiario'] == true;

    if (esDiario) {
      await docRef.update({'ultimaFechaCompletado': ReminderModel.todayKey()});
      await _notificationService.cancelInsistentRepetitions(reminderId);
    } else {
      await docRef.update({'completado': true});
      await _notificationService.cancelReminderNotification(reminderId);
    }
  }

  // Eliminar recordatorio y cancelar su alerta
  Future<void> deleteReminder(String reminderId) async {
    await _notificationService.cancelReminderNotification(reminderId);
    await _db.collection('reminders').doc(reminderId).delete();
  }

  Future<void> setReminderArchived(
    ReminderModel reminder,
    bool archived,
  ) async {
    await _db.collection('reminders').doc(reminder.id).update({
      'archivado': archived,
    });
    if (archived) {
      await _notificationService.cancelReminderNotification(reminder.id);
    }
  }

  // Actualizar recordatorio existente y reprogramar su notificación local
  Future<void> updateReminder(ReminderModel reminder) async {
    await _notificationService.cancelReminderNotification(reminder.id);
    await _db.collection('reminders').doc(reminder.id).update(reminder.toMap());
    await _notificationService.scheduleReminderNotification(reminder);
  }

  // Eliminar todos los recordatorios y el perfil del usuario en Firestore
  Future<void> deleteAllUserData(String uid) async {
    final remindersSnap = await _db
        .collection('reminders')
        .where('userId', isEqualTo: uid)
        .get();

    for (final doc in remindersSnap.docs) {
      await _notificationService.cancelReminderNotification(doc.id);
    }

    const int batchLimit = 450;
    for (int i = 0; i < remindersSnap.docs.length; i += batchLimit) {
      final batch = _db.batch();
      final chunk = remindersSnap.docs.skip(i).take(batchLimit);
      for (final doc in chunk) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }

    await _db.collection('users').doc(uid).delete();
  }
}
