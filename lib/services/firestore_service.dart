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

    if (!doc.exists) {
      final newUser = UserModel(
        uid: firebaseUser.uid,
        nombre: customName ?? firebaseUser.displayName ?? 'Usuario',
        email: firebaseUser.email ?? '',
        photoUrl: firebaseUser.photoURL,
        proveedoresVinculados: proveedores,
        creadoEn: DateTime.now(),
      );
      await userRef.set(newUser.toMap());
    } else {
      await userRef.update({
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

  // Crear nuevo recordatorio y devolver su ID generado
  Future<String> createReminder(ReminderModel reminder) async {
    final docRef = await _db.collection('reminders').add(reminder.toMap());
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

  // Marcar como completado o pendiente
  Future<void> toggleReminderCompleted(
    String reminderId,
    bool isCompleted,
  ) async {
    await _db.collection('reminders').doc(reminderId).update({
      'completado': isCompleted,
    });
  }

  // Eliminar recordatorio
  Future<void> deleteReminder(String reminderId) async {
    await _db.collection('reminders').doc(reminderId).delete();
  }
}
