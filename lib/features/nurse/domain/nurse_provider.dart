import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/domain/auth_provider.dart';
import '../../baby/domain/baby_provider.dart';
import '../data/models/nurse_models.dart';

// ── Base path: users/{uid}/babies/{babyId}/nurse ─────────────────────────────

final _nurseDocProvider = Provider<DocumentReference<Map<String, dynamic>>?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  final baby = ref.watch(activeBabyProvider);
  if (user == null || baby == null) return null;
  return FirebaseFirestore.instance
      .collection('users').doc(user.uid)
      .collection('babies').doc(baby.id)
      .collection('nurse').doc('profile');
});

// ── Nurse profile ────────────────────────────────────────────────────────────

final nurseProfileProvider = StreamProvider<NurseProfile?>((ref) {
  final doc = ref.watch(_nurseDocProvider);
  if (doc == null) return Stream.value(null);
  return doc.snapshots().map((snap) {
    if (!snap.exists) return null;
    return NurseProfile.fromMap(snap.id, snap.data()!);
  });
});

// ── Messages ─────────────────────────────────────────────────────────────────

final _messagesColProvider = Provider<CollectionReference<Map<String, dynamic>>?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  final baby = ref.watch(activeBabyProvider);
  if (user == null || baby == null) return null;
  return FirebaseFirestore.instance
      .collection('users').doc(user.uid)
      .collection('babies').doc(baby.id)
      .collection('nurse_messages');
});

final nurseMessagesProvider = StreamProvider<List<NurseMessage>>((ref) {
  final col = ref.watch(_messagesColProvider);
  if (col == null) return Stream.value([]);
  return col
      .orderBy('timestamp', descending: false)
      .limit(100)
      .snapshots()
      .map((snap) => snap.docs
          .map((d) => NurseMessage.fromMap(d.id, d.data()))
          .toList());
});

// ── Visit notes ──────────────────────────────────────────────────────────────

final _visitNotesColProvider = Provider<CollectionReference<Map<String, dynamic>>?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  final baby = ref.watch(activeBabyProvider);
  if (user == null || baby == null) return null;
  return FirebaseFirestore.instance
      .collection('users').doc(user.uid)
      .collection('babies').doc(baby.id)
      .collection('visit_notes');
});

final visitNotesProvider = StreamProvider<List<VisitNote>>((ref) {
  final col = ref.watch(_visitNotesColProvider);
  if (col == null) return Stream.value([]);
  return col
      .orderBy('date', descending: true)
      .limit(50)
      .snapshots()
      .map((snap) => snap.docs
          .map((d) => VisitNote.fromMap(d.id, d.data()))
          .toList());
});

// ── Service ──────────────────────────────────────────────────────────────────

final nurseServiceProvider = Provider<NurseService?>((ref) {
  final doc = ref.watch(_nurseDocProvider);
  final msgCol = ref.watch(_messagesColProvider);
  final notesCol = ref.watch(_visitNotesColProvider);
  if (doc == null) return null;
  return NurseService(doc, msgCol, notesCol);
});

class NurseService {
  final DocumentReference<Map<String, dynamic>> _profileDoc;
  final CollectionReference<Map<String, dynamic>>? _msgCol;
  final CollectionReference<Map<String, dynamic>>? _notesCol;

  NurseService(this._profileDoc, this._msgCol, this._notesCol);

  Future<void> saveProfile(NurseProfile profile) async {
    await _profileDoc.set(profile.toMap());
  }

  Future<void> sendMessage({required String text, required String senderName}) async {
    if (_msgCol == null) return;
    await _msgCol.add(NurseMessage(
      id: '',
      sender: 'parent',
      senderName: senderName,
      text: text,
      timestamp: DateTime.now(),
    ).toMap());
  }

  Future<void> addVisitNote(VisitNote note) async {
    if (_notesCol == null) return;
    await _notesCol.add(note.toMap());
  }
}
