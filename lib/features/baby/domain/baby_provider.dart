import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../data/models/baby_profile.dart';
import '../../auth/domain/auth_provider.dart';

// ── Firestore babies collection for current user ──────────────────────────────

final _babiesColProvider = Provider<CollectionReference<Map<String, dynamic>>?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return null;
  return FirebaseFirestore.instance.collection('users').doc(user.uid).collection('babies');
});

// ── Stream of all babies ──────────────────────────────────────────────────────

final babiesProvider = StreamProvider<List<BabyProfile>>((ref) {
  final col = ref.watch(_babiesColProvider);
  if (col == null) return Stream.value([]);
  return col.orderBy('createdAt').snapshots().map(
    (snap) => snap.docs.map((d) => BabyProfile.fromMap(d.id, d.data())).toList(),
  );
});

// ── Active baby ID (persisted in SharedPreferences) ──────────────────────────

final activeBabyIdProvider = StateNotifierProvider<ActiveBabyIdNotifier, String?>((ref) {
  return ActiveBabyIdNotifier();
});

class ActiveBabyIdNotifier extends StateNotifier<String?> {
  static const _key = 'activeBabyId';

  ActiveBabyIdNotifier() : super(null) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getString(_key);
  }

  Future<void> setActive(String id) async {
    state = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, id);
  }

  Future<void> clear() async {
    state = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

// ── Active BabyProfile ────────────────────────────────────────────────────────

final activeBabyProvider = Provider<BabyProfile?>((ref) {
  final babies = ref.watch(babiesProvider).valueOrNull ?? [];
  final activeId = ref.watch(activeBabyIdProvider);

  if (babies.isEmpty) return null;
  if (activeId != null) {
    final found = babies.where((b) => b.id == activeId).firstOrNull;
    if (found != null) return found;
  }
  // Fallback: first baby
  return babies.first;
});

// ── Baby service ──────────────────────────────────────────────────────────────

final babyServiceProvider = Provider<BabyService>((ref) {
  return BabyService(ref.watch(_babiesColProvider), ref);
});

class BabyService {
  final CollectionReference<Map<String, dynamic>>? _col;
  final Ref _ref;

  BabyService(this._col, this._ref);

  Future<void> addBaby({
    required String name,
    required DateTime birthDate,
    required BabyGender gender,
    double? initialWeightKg,
    double? initialLengthCm,
  }) async {
    if (_col == null) throw Exception('Not authenticated');
    final doc = _col.doc();
    final baby = BabyProfile(
      id: doc.id,
      name: name,
      birthDate: birthDate,
      gender: gender,
      createdAt: DateTime.now(),
    );
    await doc.set(baby.toMap());
    if (initialWeightKg != null || initialLengthCm != null) {
      await doc.collection('growth').add({
        'weightKg': ?initialWeightKg,
        'lengthCm': ?initialLengthCm,
        'timestamp': FieldValue.serverTimestamp(),
      });
    }
    await _ref.read(activeBabyIdProvider.notifier).setActive(doc.id);
  }

  Future<void> updateBaby(BabyProfile baby) async {
    if (_col == null) throw Exception('Not authenticated');
    await _col.doc(baby.id).update(baby.toMap());
  }

  Future<void> deleteBaby(String babyId) async {
    if (_col == null) throw Exception('Not authenticated');
    await _col.doc(babyId).delete();
    final activeId = _ref.read(activeBabyIdProvider);
    if (activeId == babyId) {
      await _ref.read(activeBabyIdProvider.notifier).clear();
    }
  }
}
