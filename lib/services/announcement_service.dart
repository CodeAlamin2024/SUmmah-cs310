import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/announcement.dart';
import 'firestore_guard.dart';

/// Reads and writes masjid announcements (CRUD for S1, S3, S4, S7, S8).
abstract class AnnouncementService {
  /// Every announcement, newest first, updated live.
  Stream<List<Announcement>> watchAnnouncements();

  /// Saves a new announcement and returns it with its new ID.
  Future<Announcement> create(Announcement announcement);

  Future<void> update(Announcement announcement);

  Future<void> delete(String id);
}

/// [AnnouncementService] backed by the Firestore `announcements` collection.
class FirestoreAnnouncementService implements AnnouncementService {
  FirestoreAnnouncementService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('announcements');

  @override
  Stream<List<Announcement>> watchAnnouncements() {
    final query = _collection.orderBy('publishedAt', descending: true);
    return FirestoreGuard.stream(
      query.snapshots().map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            Announcement.fromMap(doc.id, doc.data()),
        ],
      ),
    );
  }

  @override
  Future<Announcement> create(Announcement announcement) {
    return FirestoreGuard.run(() async {
      final ref = _collection.doc();
      await ref.set({
        ...announcement.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return announcement.copyWith(id: ref.id);
    });
  }

  @override
  Future<void> update(Announcement announcement) {
    return FirestoreGuard.run(
      () => _collection.doc(announcement.id).set({
        ...announcement.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)),
    );
  }

  @override
  Future<void> delete(String id) {
    return FirestoreGuard.run(() => _collection.doc(id).delete());
  }
}
