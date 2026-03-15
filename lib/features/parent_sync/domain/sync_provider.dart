import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/domain/auth_provider.dart';

// ── Sync service ─────────────────────────────────────────────────────────────

final syncServiceProvider = Provider<SyncService?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return null;
  return SyncService(user.uid);
});

class SyncService {
  final String _uid;
  final _db = FirebaseFirestore.instance;

  SyncService(this._uid);

  /// Generate a 6-digit invite code for the active baby.
  Future<String> generateCode(String babyId) async {
    final code = _randomCode();
    await _db.collection('sync_codes').doc(code).set({
      'ownerUid': _uid,
      'babyId': babyId,
      'createdAt': FieldValue.serverTimestamp(),
      // Expires in 24 hours
      'expiresAt': Timestamp.fromDate(DateTime.now().add(const Duration(hours: 24))),
    });
    return code;
  }

  /// Join using an invite code — links the baby to the current user.
  Future<JoinResult> joinWithCode(String code) async {
    final doc = await _db.collection('sync_codes').doc(code).get();
    if (!doc.exists) return JoinResult.invalidCode;

    final data = doc.data()!;
    final ownerUid = data['ownerUid'] as String;
    final babyId = data['babyId'] as String;
    final expiresAt = (data['expiresAt'] as Timestamp?)?.toDate();

    if (ownerUid == _uid) return JoinResult.ownCode;
    if (expiresAt != null && DateTime.now().isAfter(expiresAt)) return JoinResult.expired;

    // Check if already linked
    final existing = await _db
        .collection('users').doc(_uid)
        .collection('linked_babies')
        .where('ownerUid', isEqualTo: ownerUid)
        .where('babyId', isEqualTo: babyId)
        .get();
    if (existing.docs.isNotEmpty) return JoinResult.alreadyLinked;

    // Copy baby profile to linked_babies
    final babyDoc = await _db
        .collection('users').doc(ownerUid)
        .collection('babies').doc(babyId)
        .get();
    if (!babyDoc.exists) return JoinResult.invalidCode;

    final babyData = babyDoc.data()!;

    // Store link under current user
    await _db.collection('users').doc(_uid).collection('linked_babies').add({
      'ownerUid': ownerUid,
      'babyId': babyId,
      'babyName': babyData['name'] ?? '',
      'linkedAt': FieldValue.serverTimestamp(),
    });

    // Store partner info on the baby for the owner to see
    await _db
        .collection('users').doc(ownerUid)
        .collection('babies').doc(babyId)
        .update({
      'sharedWith': FieldValue.arrayUnion([_uid]),
    });

    // Delete the used code
    await _db.collection('sync_codes').doc(code).delete();

    return JoinResult.success;
  }

  /// Get linked babies (from other parents).
  Stream<List<LinkedBaby>> linkedBabiesStream() {
    return _db
        .collection('users').doc(_uid)
        .collection('linked_babies')
        .snapshots()
        .map((snap) => snap.docs.map((d) {
              final data = d.data();
              return LinkedBaby(
                linkId: d.id,
                ownerUid: data['ownerUid'] as String,
                babyId: data['babyId'] as String,
                babyName: data['babyName'] as String? ?? '',
              );
            }).toList());
  }

  /// Remove a link.
  Future<void> removeLink(String linkId) async {
    await _db.collection('users').doc(_uid).collection('linked_babies').doc(linkId).delete();
  }

  String _randomCode() {
    final rng = Random.secure();
    return List.generate(6, (_) => rng.nextInt(10)).join();
  }
}

enum JoinResult { success, invalidCode, expired, ownCode, alreadyLinked }

class LinkedBaby {
  final String linkId;
  final String ownerUid;
  final String babyId;
  final String babyName;

  const LinkedBaby({
    required this.linkId,
    required this.ownerUid,
    required this.babyId,
    required this.babyName,
  });
}

// ── Linked babies provider ───────────────────────────────────────────────────

final linkedBabiesProvider = StreamProvider<List<LinkedBaby>>((ref) {
  final service = ref.watch(syncServiceProvider);
  if (service == null) return Stream.value([]);
  return service.linkedBabiesStream();
});
