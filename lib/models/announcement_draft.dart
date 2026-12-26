import 'announcement.dart';
import 'model_parsing.dart';

class AnnouncementDraft {
  const AnnouncementDraft({
    this.title = '',
    this.description = '',
    this.category,
    this.publishDate,
    this.eventAt,
    this.location = '',
  });

  factory AnnouncementDraft.fromJson(Map<String, dynamic> json) {
    return AnnouncementDraft(
      title: ModelParsing.string(json['title']),
      description: ModelParsing.string(json['description']),
      category: AnnouncementCategory.tryFromName(json['category']),
      publishDate: ModelParsing.date(json['publishDate']),
      eventAt: ModelParsing.date(json['eventAt']),
      location: ModelParsing.string(json['location']),
    );
  }

  final String title;
  final String description;
  final AnnouncementCategory? category;
  final DateTime? publishDate;
  final DateTime? eventAt;
  final String location;

  bool get isEmpty =>
      title.trim().isEmpty &&
      description.trim().isEmpty &&
      category == null &&
      publishDate == null &&
      eventAt == null &&
      location.trim().isEmpty;

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'category': category?.name,
      'publishDate': publishDate?.toIso8601String(),
      'eventAt': eventAt?.toIso8601String(),
      'location': location,
    };
  }
}
