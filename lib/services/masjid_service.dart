import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/jumuah_info.dart';
import 'firestore_guard.dart';

/// Reads and writes this week's Jumu'ah details (S1, S4).
abstract class MasjidService {
  /// The Jumu'ah details, or null when none have been published yet.
  Stream<JumuahInfo?> watchJumuah();

  Future<void> saveJumuah(JumuahInfo info);
}

/// [MasjidService] backed by the Firestore document `masjid/jumuah`.
class FirestoreMasjidService implements MasjidService {
  FirestoreMasjidService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> get _jumuahDoc =>
      _firestore.collection('masjid').doc('jumuah');

  @override
  Stream<JumuahInfo?> watchJumuah() {
    return FirestoreGuard.stream(
      _jumuahDoc.snapshots().map(
        (snapshot) =>
            snapshot.exists ? JumuahInfo.fromMap(snapshot.data()) : null,
      ),
    );
  }

  @override
  Future<void> saveJumuah(JumuahInfo info) {
    return FirestoreGuard.run(
      () => _jumuahDoc.set({
        ...info.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
  }
}
