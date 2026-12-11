import 'package:cloud_firestore/cloud_firestore.dart';

import 'model_parsing.dart';

/// Categories students can filter announcements by. These are fixed app
/// content, so they stay in code; the announcements themselves come from
/// Firestore.
enum AnnouncementCategory {
  general('General'),
  jumuah("Jumu'ah"),
  events('Events'),
  important('Important');

  const AnnouncementCategory(this.label);

  final String label;

  /// The category stored under [name]; unknown or missing values become
  /// [general] instead of crashing.
  static AnnouncementCategory fromName(Object? name) {
    for (final category in values) {
      if (category.name == name) return category;
    }
    return general;
  }

  /// Like [fromName], but null when there is no match (for saved filters).
  static AnnouncementCategory? tryFromName(Object? name) {
    for (final category in values) {
      if (category.name == name) return category;
    }
    return null;
  }
}

/// A masjid announcement: stored in the Firestore `announcements`
/// collection, shown on S1, S3, S3.1 and S4 and managed on S7 and S8.
class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.publishedAt,
    this.imageUrl,
    this.eventTime,
    this.location,
    this.eventAt,
    this.authorId,
    this.authorName,
  });

  /// Builds an announcement from a Firestore document. Missing fields get
  /// safe defaults, so a half-filled record never crashes the app.
  factory Announcement.fromMap(String id, Map<String, dynamic>? map) {
    final data = map ?? const <String, dynamic>{};
    return Announcement(
      id: id,
      title: ModelParsing.string(
        data['title'],
        fallback: 'Untitled announcement',
      ),
      description: ModelParsing.string(data['description']),
      category: AnnouncementCategory.fromName(data['category']),
      publishedAt:
          ModelParsing.date(data['publishedAt']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      imageUrl: ModelParsing.optionalString(data['imageUrl']),
      eventTime: ModelParsing.optionalString(data['eventTime']),
      location: ModelParsing.optionalString(data['location']),
      eventAt: ModelParsing.date(data['eventAt']),
      authorId: ModelParsing.optionalString(data['authorId']),
      authorName: ModelParsing.optionalString(data['authorName']),
    );
  }

  /// Empty for a new announcement that has not been saved yet.
  final String id;
  final String title;
  final String description;
  final AnnouncementCategory category;
  final DateTime publishedAt;

  /// Optional image loaded from the network.
  final String? imageUrl;

  /// Optional event details, shown on the detail screen.
  final String? eventTime;
  final String? location;
  final DateTime? eventAt;

  /// The admin who published it (Firebase Auth user ID) and their name.
  /// Only that admin can edit or delete it.
  final String? authorId;
  final String? authorName;

  bool get hasEventDetails => eventTime != null || location != null;

  /// The Firestore fields. Null values are written too, so clearing a field
  /// in the form also clears it in the database.
  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'category': category.name,
      'publishedAt': Timestamp.fromDate(publishedAt),
      'imageUrl': imageUrl,
      'eventTime': eventTime,
      'location': location,
      'eventAt': eventAt == null ? null : Timestamp.fromDate(eventAt!),
      'authorId': authorId,
      'authorName': authorName,
    };
  }

  Announcement copyWith({
    String? id,
    String? title,
    String? description,
    AnnouncementCategory? category,
    DateTime? publishedAt,
    String? authorId,
    String? authorName,
  }) {
    return Announcement(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      publishedAt: publishedAt ?? this.publishedAt,
      imageUrl: imageUrl,
      eventTime: eventTime,
      location: location,
      eventAt: eventAt,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
    );
  }

  Announcement withEventDetails({
    required String? eventTime,
    required String? location,
    required DateTime? eventAt,
  }) {
    return Announcement(
      id: id,
      title: title,
      description: description,
      category: category,
      publishedAt: publishedAt,
      imageUrl: imageUrl,
      eventTime: eventTime,
      location: location,
      eventAt: eventAt,
      authorId: authorId,
      authorName: authorName,
    );
  }
}
