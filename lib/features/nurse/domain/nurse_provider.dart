import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/domain/auth_provider.dart';
import '../../baby/domain/baby_provider.dart';
import '../data/models/nurse_models.dart';

final _db = FirebaseFirestore.instance;

// ── Global nurses collection (admin creates these) ───────────────────────────

final allNursesProvider = StreamProvider<List<NurseProfile>>((ref) {
  return _db.collection('nurses').orderBy('name').snapshots().map(
      (snap) => snap.docs.map((d) => NurseProfile.fromMap(d.id, d.data())).toList());
});

// ── User's linked nurse ID (stored on baby doc) ─────────────────────────────

final _babyDocProvider = Provider<DocumentReference<Map<String, dynamic>>?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  final baby = ref.watch(activeBabyProvider);
  if (user == null || baby == null) return null;
  return _db.collection('users').doc(user.uid).collection('babies').doc(baby.id);
});

final linkedNurseIdProvider = StreamProvider<String?>((ref) {
  final doc = ref.watch(_babyDocProvider);
  if (doc == null) return Stream.value(null);
  return doc.snapshots().map((snap) => snap.data()?['nurseId'] as String?);
});

// ── Linked nurse profile ────────────────────────────────────────────────────

final linkedNurseProvider = StreamProvider<NurseProfile?>((ref) {
  final nurseId = ref.watch(linkedNurseIdProvider).valueOrNull;
  if (nurseId == null) return Stream.value(null);
  return _db.collection('nurses').doc(nurseId).snapshots().map((snap) {
    if (!snap.exists) return null;
    return NurseProfile.fromMap(snap.id, snap.data()!);
  });
});

// ── Messages — shared path: nurses/{nurseId}/conversations/{babyId}/messages
//    Both parents linked to the same baby+nurse see the same chat.

final _messagesColProvider = Provider<CollectionReference<Map<String, dynamic>>?>((ref) {
  final nurseId = ref.watch(linkedNurseIdProvider).valueOrNull;
  final baby = ref.watch(activeBabyProvider);
  if (nurseId == null || baby == null) return null;
  return _db.collection('nurses').doc(nurseId)
      .collection('conversations').doc(baby.id)
      .collection('messages');
});

final nurseMessagesProvider = StreamProvider<List<NurseMessage>>((ref) {
  final col = ref.watch(_messagesColProvider);
  if (col == null) return Stream.value([]);
  return col.orderBy('timestamp', descending: false).limit(100).snapshots().map(
      (snap) => snap.docs.map((d) => NurseMessage.fromMap(d.id, d.data())).toList());
});

// ── Visit notes — also shared: nurses/{nurseId}/conversations/{babyId}/visit_notes

final _visitNotesColProvider = Provider<CollectionReference<Map<String, dynamic>>?>((ref) {
  final nurseId = ref.watch(linkedNurseIdProvider).valueOrNull;
  final baby = ref.watch(activeBabyProvider);
  if (nurseId == null || baby == null) return null;
  return _db.collection('nurses').doc(nurseId)
      .collection('conversations').doc(baby.id)
      .collection('visit_notes');
});

final visitNotesProvider = StreamProvider<List<VisitNote>>((ref) {
  final col = ref.watch(_visitNotesColProvider);
  if (col == null) return Stream.value([]);
  return col.orderBy('date', descending: true).limit(50).snapshots().map(
      (snap) => snap.docs.map((d) => VisitNote.fromMap(d.id, d.data())).toList());
});

// ── Service ─────────────────────────────────────────────────────────────────

final nurseServiceProvider = Provider<NurseService?>((ref) {
  final babyDoc = ref.watch(_babyDocProvider);
  final msgCol = ref.watch(_messagesColProvider);
  final notesCol = ref.watch(_visitNotesColProvider);
  if (babyDoc == null) return null;
  return NurseService(babyDoc, msgCol, notesCol);
});

class NurseService {
  final DocumentReference<Map<String, dynamic>> _babyDoc;
  final CollectionReference<Map<String, dynamic>>? _msgCol;
  final CollectionReference<Map<String, dynamic>>? _notesCol;

  NurseService(this._babyDoc, this._msgCol, this._notesCol);

  // ── Admin: create/update/delete nurse in global collection ──────────────

  static Future<void> createNurse(NurseProfile nurse) async {
    await _db.collection('nurses').add(nurse.toMap());
  }

  static Future<void> updateNurse(NurseProfile nurse) async {
    await _db.collection('nurses').doc(nurse.id).update(nurse.toMap());
  }

  static Future<void> deleteNurse(String nurseId) async {
    await _db.collection('nurses').doc(nurseId).delete();
  }

  // ── User: link/unlink nurse ─────────────────────────────────────────────

  Future<void> linkNurse(String nurseId) async {
    await _babyDoc.update({'nurseId': nurseId});
  }

  Future<void> unlinkNurse() async {
    await _babyDoc.update({'nurseId': FieldValue.delete()});
  }

  // ── Messages ────────────────────────────────────────────────────────────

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

  // ── Visit notes ─────────────────────────────────────────────────────────

  Future<void> addVisitNote(VisitNote note) async {
    if (_notesCol == null) return;
    await _notesCol.add(note.toMap());
  }
}
