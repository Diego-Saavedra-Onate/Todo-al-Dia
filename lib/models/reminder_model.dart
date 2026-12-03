import 'package:cloud_firestore/cloud_firestore.dart';

enum ReminderCategory { medica, pago, evento, otro }

class ReminderModel {
  final String id;
  final String userId;
  final String titulo;
  final ReminderCategory categoria;
  final DateTime fechaHora;
  final String? ubicacionOEntidad;
  final String? subcategoria;
  final String? notas;
  final bool completado;
  final int horasAvisoAnticipado;
  final int notif24hId;
  final int notifAnticipadaId;

  ReminderModel({
    required this.id,
    required this.userId,
    required this.titulo,
    required this.categoria,
    required this.fechaHora,
    this.ubicacionOEntidad,
    this.subcategoria,
    this.notas,
    this.completado = false,
    this.horasAvisoAnticipado = 4,
    required this.notif24hId,
    required this.notifAnticipadaId,
  });

  factory ReminderModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ReminderModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      titulo: data['titulo'] ?? '',
      categoria: ReminderCategory.values.firstWhere(
        (e) => e.name == (data['categoria'] ?? 'otro'),
        orElse: () => ReminderCategory.otro,
      ),
      fechaHora: (data['fechaHora'] as Timestamp).toDate(),
      ubicacionOEntidad: data['ubicacionOEntidad'],
      subcategoria: data['subcategoria'],
      notas: data['notas'],
      completado: data['completado'] ?? false,
      horasAvisoAnticipado: data['horasAvisoAnticipado'] ?? 4,
      notif24hId: data['notif24hId'] ?? 0,
      notifAnticipadaId: data['notifAnticipadaId'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'titulo': titulo,
      'categoria': categoria.name,
      'fechaHora': Timestamp.fromDate(fechaHora),
      'ubicacionOEntidad': ubicacionOEntidad,
      'subcategoria': subcategoria,
      'notas': notas,
      'completado': completado,
      'horasAvisoAnticipado': horasAvisoAnticipado,
      'notif24hId': notif24hId,
      'notifAnticipadaId': notifAnticipadaId,
    };
  }
}
