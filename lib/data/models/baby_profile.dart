import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

enum BabyGender { boy, girl, other }

class BabyProfile extends Equatable {
  final String id;
  final String name;
  final DateTime birthDate;
  final BabyGender gender;
  final DateTime createdAt;

  const BabyProfile({
    required this.id,
    required this.name,
    required this.birthDate,
    required this.gender,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'name': name,
    'birthDate': Timestamp.fromDate(birthDate),
    'gender': gender.name,
    'createdAt': Timestamp.fromDate(createdAt),
  };

  factory BabyProfile.fromMap(String id, Map<String, dynamic> map) => BabyProfile(
    id: id,
    name: map['name'] as String,
    birthDate: (map['birthDate'] as Timestamp).toDate(),
    gender: BabyGender.values.firstWhere(
      (g) => g.name == map['gender'],
      orElse: () => BabyGender.other,
    ),
    createdAt: (map['createdAt'] as Timestamp).toDate(),
  );

  @override
  List<Object?> get props => [id, name, birthDate, gender, createdAt];
}
