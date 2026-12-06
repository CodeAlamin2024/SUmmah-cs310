import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/prayer_schedule.dart';
import 'firestore_guard.dart';

/// Reads and writes the prayer timetable (S1, S2, S7, S9).
abstract class TimetableService {
  /// Every published day, earliest first, updated live.
  Stream<List<DaySchedule>> watchDays();

  /// Adds or replaces a day. When an admin moves a day to another date,
  /// [replacing] is the old date, which is removed in the same write.
  Future<void> saveDay(DaySchedule day, {DateTime? replacing});

  Future<void> deleteDay(DateTime date);
}

/// [TimetableService] backed by the Firestore `timetable` collection, with
/// one document per day whose ID is the date ("2026-12-06").
class FirestoreTimetableService implements TimetableService {
  FirestoreTimetableService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('timetable');

  @override
  Stream<List<DaySchedule>> watchDays() {
    return FirestoreGuard.stream(
      _collection
          .orderBy('date')
          .snapshots()
          .map(
            (snapshot) => [
              for (final doc in snapshot.docs)
                ?DaySchedule.fromMap(doc.id, doc.data()),
            ],
          ),
    );
  }

  @override
  Future<void> saveDay(DaySchedule day, {DateTime? replacing}) {
    return FirestoreGuard.run(() {
      final batch = _firestore.batch();
      if (replacing != null) {
        final oldKey = DaySchedule.dateKeyFor(replacing);
        if (oldKey != day.dateKey) batch.delete(_collection.doc(oldKey));
      }
      batch.set(_collection.doc(day.dateKey), {
        ...day.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return batch.commit();
    });
  }

  @override
  Future<void> deleteDay(DateTime date) {
    return FirestoreGuard.run(
      () => _collection.doc(DaySchedule.dateKeyFor(date)).delete(),
    );
  }
}
