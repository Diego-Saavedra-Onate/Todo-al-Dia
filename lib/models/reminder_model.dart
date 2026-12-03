import 'package:cloud_firestore/cloud_firestore.dart';

enum ReminderCategory {
  citaMedica('cita_medica', 'Cita Médica'),
  pago('pago', 'Pago / Cuenta'),
  evento('evento', 'Evento / Trámite');

  final String value;
  final String label;
  const ReminderCategory(this.value, this.label);

  static ReminderCategory fromValue(String? val) {
    return ReminderCategory.values.firstWhere(
      (e) => e.value == val,
      orElse: () => ReminderCategory.evento,
    );
  }
}

class ReminderModel {
  final String id;
  final String userId;
  final String titulo;
  final String descripcion;
  final ReminderCategory categoria;
  final DateTime fechaHora;
  final int minutosAnticipacion;
  final bool completado;

  ReminderModel({
    required this.id,
    required this.userId,
    required this.titulo,
    this.descripcion = '',
    required this.categoria,
    required this.fechaHora,
    this.minutosAnticipacion = 60,
    this.completado = false,
  });

  factory ReminderModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ReminderModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      titulo: data['titulo'] ?? '',
      descripcion: data['descripcion'] ?? '',
      categoria: ReminderCategory.fromValue(data['categoria']),
      fechaHora: (data['fechaHora'] as Timestamp).toDate(),
      minutosAnticipacion: data['minutosAnticipacion'] ?? 60,
      completado: data['completado'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'titulo': titulo,
      'descripcion': descripcion,
      'categoria': categoria.value,
      'fechaHora': Timestamp.fromDate(fechaHora),
      'minutosAnticipacion': minutosAnticipacion,
      'completado': completado,
    };
  }
}
