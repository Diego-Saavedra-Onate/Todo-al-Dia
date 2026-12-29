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
  final bool esDiario;
  final bool esInsistente;
  final String? ultimaFechaCompletado;
  final bool archivado;

  ReminderModel({
    required this.id,
    required this.userId,
    required this.titulo,
    this.descripcion = '',
    required this.categoria,
    required this.fechaHora,
    this.minutosAnticipacion = 60,
    this.completado = false,
    this.esDiario = false,
    this.esInsistente = false,
    this.ultimaFechaCompletado,
    this.archivado = false,
  });

  static String todayKey() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  /// Para recordatorios diarios, verifica si ya se completó el día de hoy.
  bool get isCompletedToday {
    if (!esDiario) return completado;
    return ultimaFechaCompletado == todayKey();
  }

  /// Indica si el recordatorio puntual debe mostrarse en Archivados
  /// (por archivado manual o por haber pasado más de 15 días).
  bool isArchivedAt(DateTime archiveCutoff) {
    if (esDiario) return false;
    return archivado || fechaHora.isBefore(archiveCutoff);
  }

  factory ReminderModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final categoria = ReminderCategory.fromValue(data['categoria']);
    final bool defaultInsistente =
        categoria == ReminderCategory.citaMedica || (data['esDiario'] ?? false);

    return ReminderModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      titulo: data['titulo'] ?? '',
      descripcion: data['descripcion'] ?? '',
      categoria: categoria,
      fechaHora: (data['fechaHora'] as Timestamp).toDate(),
      minutosAnticipacion: data['minutosAnticipacion'] ?? 60,
      completado: data['completado'] ?? false,
      esDiario: data['esDiario'] ?? false,
      esInsistente: data['esInsistente'] ?? defaultInsistente,
      ultimaFechaCompletado: data['ultimaFechaCompletado'],
      archivado: data['archivado'] ?? false,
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
      'esDiario': esDiario,
      'esInsistente': esInsistente,
      'ultimaFechaCompletado': ultimaFechaCompletado,
      'archivado': archivado,
    };
  }
}
