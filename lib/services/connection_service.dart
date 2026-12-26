import 'package:cloud_firestore/cloud_firestore.dart';

abstract class ConnectionService {
  Stream<bool> watchOnline();
}

class FirestoreConnectionService implements ConnectionService {
  FirestoreConnectionService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<bool> watchOnline() {
    return _firestore
        .collection('masjid')
        .doc('jumuah')
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) => !snapshot.metadata.isFromCache);
  }
}
