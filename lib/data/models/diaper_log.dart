import 'package:equatable/equatable.dart';

class DiaperLog extends Equatable {
  final String id;
  final DateTime timestamp;

  const DiaperLog({
    required this.id,
    required this.timestamp,
  });

  String get summary => 'Diaper changed';

  @override
  List<Object?> get props => [id, timestamp];
}
