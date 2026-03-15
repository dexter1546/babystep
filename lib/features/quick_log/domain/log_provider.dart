import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/domain/auth_provider.dart';
import '../../baby/domain/baby_provider.dart';

// ── Logs collection ───────────────────────────────────────────────────────────

final logsColProvider = Provider<CollectionReference<Map<String, dynamic>>?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  final baby = ref.watch(activeBabyProvider);
  if (user == null || baby == null) return null;
  return FirebaseFirestore.instance
      .collection('users').doc(user.uid)
      .collection('babies').doc(baby.id)
      .collection('logs');
});

// ── Per-baby sleep status ─────────────────────────────────────────────────────

final babySleepStatusProvider = StreamProvider.family<DateTime?, String>((ref, babyId) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(null);
  final now = DateTime.now();
  final startOfDay = DateTime(now.year, now.month, now.day);
  return FirebaseFirestore.instance
      .collection('users').doc(user.uid)
      .collection('babies').doc(babyId)
      .collection('logs')
      .where('type', isEqualTo: 'sleep')
      .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
      .orderBy('timestamp', descending: true)
      .limit(1)
      .snapshots()
      .map((snap) {
        if (snap.docs.isEmpty) return null;
        final data = snap.docs.first.data();
        if (data['eventType'] == 'fellAsleep') {
          final ts = data['timestamp'];
          return ts is Timestamp ? ts.toDate() : null;
        }
        return null;
      });
});

// ── Today's logs stream ───────────────────────────────────────────────────────

final todayLogsProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  final col = ref.watch(logsColProvider);
  if (col == null) return Stream.value([]);
  final now = DateTime.now();
  final startOfDay = DateTime(now.year, now.month, now.day);
  return col
      .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
      .orderBy('timestamp', descending: true)
      .snapshots()
      .map((snap) => snap.docs
          .map((d) => {...d.data(), 'id': d.id})
          .toList());
});

// ── All logs stream (last 200, newest first) ─────────────────────────────────

final allLogsProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  final col = ref.watch(logsColProvider);
  if (col == null) return Stream.value([]);
  return col
      .orderBy('timestamp', descending: true)
      .limit(200)
      .snapshots()
      .map((snap) => snap.docs
          .map((d) => {...d.data(), 'id': d.id})
          .toList());
});

// ── Log service ───────────────────────────────────────────────────────────────

final logServiceProvider = Provider<LogService>((ref) {
  return LogService(ref.watch(logsColProvider));
});

class LogService {
  final CollectionReference<Map<String, dynamic>>? _col;
  LogService(this._col);

  Future<void> logFeeding({
    required String feedingType,
    String? side,
    int? durationSeconds,
    String? content,
    int? ml,
    int? mlConsumed,
    int? scoops,
    String? foodType,
    int? grams,
  }) async {
    if (_col == null) throw Exception('Not available');
    await _col.add({
      'type': 'feeding',
      'feedingType': feedingType,
      'side': ?side,
      'durationSeconds': ?durationSeconds,
      'content': ?content,
      'ml': ?ml,
      'mlConsumed': ?mlConsumed,
      'scoops': ?scoops,
      'foodType': ?foodType,
      'grams': ?grams,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<void> logSleep({required String eventType, required DateTime time}) async {
    if (_col == null) throw Exception('Not available');
    await _col.add({
      'type': 'sleep',
      'eventType': eventType,
      'timestamp': Timestamp.fromDate(time),
    });
  }

  Future<void> logDiaper() async {
    if (_col == null) throw Exception('Not available');
    await _col.add({
      'type': 'diaper',
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateLog(String logId, Map<String, dynamic> data) async {
    if (_col == null) throw Exception('Not available');
    await _col.doc(logId).update(data);
  }

  Future<void> deleteLog(String logId) async {
    if (_col == null) throw Exception('Not available');
    await _col.doc(logId).delete();
  }
}
