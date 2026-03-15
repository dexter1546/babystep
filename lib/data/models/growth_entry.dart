import 'package:cloud_firestore/cloud_firestore.dart';

class GrowthEntry {
  final String id;
  final double? weightKg;
  final double? lengthCm;
  final DateTime timestamp;

  const GrowthEntry({
    required this.id,
    this.weightKg,
    this.lengthCm,
    required this.timestamp,
  });

  factory GrowthEntry.fromMap(Map<String, dynamic> map) => GrowthEntry(
        id: map['id'] as String,
        weightKg: (map['weightKg'] as num?)?.toDouble(),
        lengthCm: (map['lengthCm'] as num?)?.toDouble(),
        timestamp: (map['timestamp'] as Timestamp).toDate(),
      );

  Map<String, dynamic> toMap() => {
        if (weightKg != null) 'weightKg': weightKg,
        if (lengthCm != null) 'lengthCm': lengthCm,
        'timestamp': Timestamp.fromDate(timestamp),
      };
}
