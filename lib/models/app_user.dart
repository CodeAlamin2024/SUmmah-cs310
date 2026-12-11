import 'model_parsing.dart';

/// A signed-in masjid admin. The ID is the Firebase Auth user ID; the
/// profile is stored in Firestore at `users/{uid}`, readable only by that
/// user.
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    this.fullName,
    this.createdAt,
  });

  factory AppUser.fromMap(String uid, Map<String, dynamic>? map) {
    final data = map ?? const <String, dynamic>{};
    return AppUser(
      uid: uid,
      email: ModelParsing.string(data['email']),
      fullName: ModelParsing.optionalString(data['fullName']),
      createdAt: ModelParsing.date(data['createdAt']),
    );
  }

  final String uid;
  final String email;
  final String? fullName;
  final DateTime? createdAt;

  /// The name shown in the app: the full name, or the email without one.
  String get displayName {
    final name = fullName;
    return name == null || name.isEmpty ? email : name;
  }

  Map<String, dynamic> toMap() => {'fullName': fullName, 'email': email};

  AppUser copyWith({String? fullName}) {
    return AppUser(
      uid: uid,
      email: email,
      fullName: fullName ?? this.fullName,
      createdAt: createdAt,
    );
  }
}
