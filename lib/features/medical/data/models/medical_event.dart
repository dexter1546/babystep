import 'package:cloud_firestore/cloud_firestore.dart';

enum MedicalEventType { nurse, doctor }

extension MedicalEventTypeInfo on MedicalEventType {
  String get label {
    switch (this) {
      case MedicalEventType.nurse:  return 'Nurse';
      case MedicalEventType.doctor: return 'Doctor';
    }
  }
}

class MedicalEvent {
  final String id;
  final String title;
  final DateTime dateTime;
  final MedicalEventType type;
  final List<String> questions;
  final bool completed;
  final String? notes;

  const MedicalEvent({
    required this.id,
    required this.title,
    required this.dateTime,
    required this.type,
    this.questions = const [],
    this.completed = false,
    this.notes,
  });

  factory MedicalEvent.fromMap(String id, Map<String, dynamic> map) {
    return MedicalEvent(
      id: id,
      title: map['title'] as String,
      dateTime: (map['dateTime'] as Timestamp).toDate(),
      type: MedicalEventType.values.firstWhere(
        (t) => t.name == map['type'],
        orElse: () => MedicalEventType.nurse,
      ),
      questions: List<String>.from(map['questions'] ?? []),
      completed: map['completed'] as bool? ?? false,
      notes: map['notes'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
    'title': title,
    'dateTime': Timestamp.fromDate(dateTime),
    'type': type.name,
    'questions': questions,
    'completed': completed,
    if (notes != null) 'notes': notes,
  };

  MedicalEvent copyWith({
    String? title,
    DateTime? dateTime,
    MedicalEventType? type,
    List<String>? questions,
    bool? completed,
    String? notes,
  }) => MedicalEvent(
    id: id,
    title: title ?? this.title,
    dateTime: dateTime ?? this.dateTime,
    type: type ?? this.type,
    questions: questions ?? this.questions,
    completed: completed ?? this.completed,
    notes: notes ?? this.notes,
  );
}
