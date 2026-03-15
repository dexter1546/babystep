import 'package:cloud_firestore/cloud_firestore.dart';

class NurseProfile {
  final String id;
  final String name;
  final String? district;
  final String? phone;

  const NurseProfile({required this.id, required this.name, this.district, this.phone});

  factory NurseProfile.fromMap(String id, Map<String, dynamic> map) => NurseProfile(
        id: id,
        name: map['name'] as String? ?? '',
        district: map['district'] as String?,
        phone: map['phone'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        if (district != null) 'district': district,
        if (phone != null) 'phone': phone,
      };
}

class NurseMessage {
  final String id;
  final String sender; // 'parent' or 'nurse'
  final String senderName;
  final String text;
  final DateTime timestamp;

  const NurseMessage({
    required this.id,
    required this.sender,
    required this.senderName,
    required this.text,
    required this.timestamp,
  });

  factory NurseMessage.fromMap(String id, Map<String, dynamic> map) => NurseMessage(
        id: id,
        sender: map['sender'] as String? ?? 'parent',
        senderName: map['senderName'] as String? ?? '',
        text: map['text'] as String? ?? '',
        timestamp: (map['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      );

  Map<String, dynamic> toMap() => {
        'sender': sender,
        'senderName': senderName,
        'text': text,
        'timestamp': Timestamp.fromDate(timestamp),
      };
}

class VisitNote {
  final String id;
  final DateTime date;
  final String note;
  final List<String> tags; // e.g. ['weight', 'length', 'skin']

  const VisitNote({required this.id, required this.date, required this.note, required this.tags});

  factory VisitNote.fromMap(String id, Map<String, dynamic> map) => VisitNote(
        id: id,
        date: (map['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
        note: map['note'] as String? ?? '',
        tags: (map['tags'] as List<dynamic>?)?.cast<String>() ?? [],
      );

  Map<String, dynamic> toMap() => {
        'date': Timestamp.fromDate(date),
        'note': note,
        'tags': tags,
      };
}
