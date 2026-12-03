import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String nombre;
  final String email;
  final String? photoUrl;
  final List<String> proveedoresVinculados;
  final DateTime creadoEn;

  UserModel({
    required this.uid,
    required this.nombre,
    required this.email,
    this.photoUrl,
    required this.proveedoresVinculados,
    required this.creadoEn,
  });

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel(
      uid: doc.id,
      nombre: data['nombre'] ?? 'Usuario',
      email: data['email'] ?? '',
      photoUrl: data['photoUrl'],
      proveedoresVinculados: List<String>.from(
        data['proveedoresVinculados'] ?? [],
      ),
      creadoEn: (data['creadoEn'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nombre': nombre,
      'email': email,
      'photoUrl': photoUrl,
      'proveedoresVinculados': proveedoresVinculados,
      'creadoEn': Timestamp.fromDate(creadoEn),
    };
  }
}
