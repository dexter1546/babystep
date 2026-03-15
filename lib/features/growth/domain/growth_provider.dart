import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/domain/auth_provider.dart';
import '../../baby/domain/baby_provider.dart';
import '../../../data/models/growth_entry.dart';

// ── Collection reference ──────────────────────────────────────────────────────

final growthColProvider = Provider<CollectionReference<Map<String, dynamic>>?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  final baby = ref.watch(activeBabyProvider);
  if (user == null || baby == null) return null;
  return FirebaseFirestore.instance
      .collection('users').doc(user.uid)
      .collection('babies').doc(baby.id)
      .collection('growth');
});

// ── Latest entry stream ───────────────────────────────────────────────────────

final latestGrowthProvider = StreamProvider<GrowthEntry?>((ref) {
  final col = ref.watch(growthColProvider);
  if (col == null) return Stream.value(null);
  return col
      .orderBy('timestamp', descending: true)
      .limit(1)
      .snapshots()
      .map((snap) {
        if (snap.docs.isEmpty) return null;
        final doc = snap.docs.first;
        return GrowthEntry.fromMap({...doc.data(), 'id': doc.id});
      });
});

// ── Service ───────────────────────────────────────────────────────────────────

final growthServiceProvider = Provider<GrowthService>((ref) {
  return GrowthService(ref.watch(growthColProvider));
});

class GrowthService {
  final CollectionReference<Map<String, dynamic>>? _col;
  GrowthService(this._col);

  Future<void> addEntry({double? weightKg, double? lengthCm}) async {
    if (_col == null) throw Exception('Not available');
    await _col.add({
      'weightKg': ?weightKg,
      'lengthCm': ?lengthCm,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }
}
