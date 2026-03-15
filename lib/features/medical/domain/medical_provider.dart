import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/medical_event.dart';
import '../../baby/domain/baby_provider.dart';

// ── Collection ref helper ─────────────────────────────────────────────────────

CollectionReference? _col(String? uid, String? babyId) {
  if (uid == null || babyId == null) return null;
  return FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('babies')
      .doc(babyId)
      .collection('medical_events');
}

// ── Stream provider ───────────────────────────────────────────────────────────

final medicalEventsProvider = StreamProvider<List<MedicalEvent>>((ref) {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  final babyId = ref.watch(activeBabyIdProvider);
  final col = _col(uid, babyId);
  if (col == null) return Stream.value([]);

  return col
      .orderBy('dateTime')
      .snapshots()
      .map((snap) => snap.docs
          .map((d) => MedicalEvent.fromMap(d.id, d.data() as Map<String, dynamic>))
          .toList());
});

// ── Service ───────────────────────────────────────────────────────────────────

class MedicalService {
  final CollectionReference _col;
  MedicalService(this._col);

  Future<void> addEvent(MedicalEvent event) =>
      _col.add(event.toMap());

  Future<void> updateEvent(MedicalEvent event) =>
      _col.doc(event.id).update(event.toMap());

  Future<void> deleteEvent(String id) =>
      _col.doc(id).delete();

  Future<void> updateQuestions(String eventId, List<String> questions) =>
      _col.doc(eventId).update({'questions': questions});

  Future<void> toggleCompleted(MedicalEvent event) =>
      _col.doc(event.id).update({'completed': !event.completed});
}

final medicalServiceProvider = Provider<MedicalService?>((ref) {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  final babyId = ref.watch(activeBabyIdProvider);
  final col = _col(uid, babyId);
  if (col == null) return null;
  return MedicalService(col);
});
