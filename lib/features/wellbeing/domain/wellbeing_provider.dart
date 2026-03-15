import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/domain/auth_provider.dart';
import '../data/models/wellbeing_entry.dart';

final _wellbeingColProvider = Provider<CollectionReference<Map<String, dynamic>>?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return null;
  return FirebaseFirestore.instance
      .collection('users').doc(user.uid)
      .collection('wellbeing');
});

// Last 7 entries for history
final wellbeingHistoryProvider = StreamProvider<List<WellbeingEntry>>((ref) {
  final col = ref.watch(_wellbeingColProvider);
  if (col == null) return Stream.value([]);
  return col
      .orderBy('date', descending: true)
      .limit(7)
      .snapshots()
      .map((snap) => snap.docs
          .map((d) => WellbeingEntry.fromMap(d.id, d.data()))
          .toList());
});

// Today's entry
final todayWellbeingProvider = StreamProvider<WellbeingEntry?>((ref) {
  final col = ref.watch(_wellbeingColProvider);
  if (col == null) return Stream.value(null);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return col
      .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(today))
      .where('date', isLessThan: Timestamp.fromDate(today.add(const Duration(days: 1))))
      .limit(1)
      .snapshots()
      .map((snap) => snap.docs.isEmpty
          ? null
          : WellbeingEntry.fromMap(snap.docs.first.id, snap.docs.first.data()));
});

final wellbeingServiceProvider = Provider<WellbeingService?>((ref) {
  return WellbeingService(ref.watch(_wellbeingColProvider));
});

class WellbeingService {
  final CollectionReference<Map<String, dynamic>>? _col;
  WellbeingService(this._col);

  Future<void> save(WellbeingEntry entry) async {
    if (_col == null) return;
    if (entry.id.isEmpty) {
      await _col.add(entry.toMap());
    } else {
      await _col.doc(entry.id).update(entry.toMap());
    }
  }
}
