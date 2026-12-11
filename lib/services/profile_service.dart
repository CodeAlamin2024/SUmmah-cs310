import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';
import 'firestore_guard.dart';
import 'service_exception.dart';

abstract class ProfileService {
  Stream<AppUser?> watchProfile(String uid);

  Future<void> saveProfile(AppUser profile);
}

class FirestoreProfileService implements ProfileService {
  FirestoreProfileService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _profileDoc(String uid) =>
      _firestore.collection('users').doc(uid);

  @override
  Stream<AppUser?> watchProfile(String uid) {
    return FirestoreGuard.stream(
      _profileDoc(uid).snapshots().map(
        (snapshot) =>
            snapshot.exists ? AppUser.fromMap(uid, snapshot.data()) : null,
      ),
    );
  }

  @override
  Future<void> saveProfile(AppUser profile) async {
    await FirestoreGuard.run(
      () => _profileDoc(profile.uid).set({
        ...profile.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)),
    );

    final user = _auth.currentUser;
    final name = profile.fullName;
    if (user == null || user.uid != profile.uid || name == null) return;
    try {
      await user.updateDisplayName(name);
    } on FirebaseAuthException {
      throw const ServiceException(
        'Your profile was saved, but the name shown after signing in could '
        'not be updated. Please try again.',
      );
    }
  }
}
