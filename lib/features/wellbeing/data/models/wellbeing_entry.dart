import 'package:cloud_firestore/cloud_firestore.dart';

enum Mood { great, good, okay, tired, bad }

extension MoodExt on Mood {
  String get emoji => switch (this) {
        Mood.great => '😊',
        Mood.good => '🙂',
        Mood.okay => '😐',
        Mood.tired => '😴',
        Mood.bad => '😢',
      };
  String get label => switch (this) {
        Mood.great => 'Great',
        Mood.good => 'Good',
        Mood.okay => 'Okay',
        Mood.tired => 'Tired',
        Mood.bad => 'Not good',
      };
}

class WellbeingEntry {
  final String id;
  final DateTime date;
  final Mood mood;
  final int stressLevel; // 1-5
  final double sleepHours;
  final List<String> selfCare; // e.g. ['ate_well', 'shower', 'outside', 'exercise', 'social']
  final String? note;

  const WellbeingEntry({
    required this.id,
    required this.date,
    required this.mood,
    required this.stressLevel,
    required this.sleepHours,
    required this.selfCare,
    this.note,
  });

  factory WellbeingEntry.fromMap(String id, Map<String, dynamic> map) => WellbeingEntry(
        id: id,
        date: (map['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
        mood: Mood.values.firstWhere(
          (m) => m.name == map['mood'],
          orElse: () => Mood.okay,
        ),
        stressLevel: (map['stressLevel'] as int?) ?? 3,
        sleepHours: (map['sleepHours'] as num?)?.toDouble() ?? 0,
        selfCare: (map['selfCare'] as List<dynamic>?)?.cast<String>() ?? [],
        note: map['note'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'date': Timestamp.fromDate(date),
        'mood': mood.name,
        'stressLevel': stressLevel,
        'sleepHours': sleepHours,
        'selfCare': selfCare,
        if (note != null) 'note': note,
      };
}
