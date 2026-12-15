import 'model_parsing.dart';

/// This week's Friday prayer details shown on S4 and previewed on S1.
/// Stored in Firestore as the single document `masjid/jumuah`.
///
/// The date is not stored: the app always shows the next Friday (see
/// PrayerService.nextFriday), so the screen never goes out of date.
class JumuahInfo {
  const JumuahInfo({
    required this.khutbahTime,
    required this.salahTime,
    required this.locationName,
    required this.locationNote,
    required this.khutbahNote,
    this.notices = const [],
    this.khutbahUrlTr,
    this.khutbahUrlEn,
    this.updatedBy,
  });

  /// Reads the document. Missing fields become placeholders such as
  /// "To be announced", so a half-filled record never crashes S4.
  factory JumuahInfo.fromMap(Map<String, dynamic>? map) {
    final data = map ?? const <String, dynamic>{};
    return JumuahInfo(
      khutbahTime: ModelParsing.string(data['khutbahTime'], fallback: '--:--'),
      salahTime: ModelParsing.string(data['salahTime'], fallback: '--:--'),
      locationName: ModelParsing.string(
        data['locationName'],
        fallback: 'Sabancı University Masjid',
      ),
      locationNote: ModelParsing.string(
        data['locationNote'],
        fallback: 'To be announced.',
      ),
      khutbahNote: ModelParsing.string(
        data['khutbahNote'],
        fallback: 'To be announced.',
      ),
      notices: ModelParsing.stringList(data['notices']),
      khutbahUrlTr: ModelParsing.optionalString(data['khutbahUrlTr']),
      khutbahUrlEn: ModelParsing.optionalString(data['khutbahUrlEn']),
      updatedBy: ModelParsing.optionalString(data['updatedBy']),
    );
  }

  final String khutbahTime; // "13:00"
  final String salahTime; // "13:20"
  final String locationName;
  final String locationNote;
  final String khutbahNote;

  /// Short lines for the "Congregation notices" card.
  final List<String> notices;

  final String? khutbahUrlTr;
  final String? khutbahUrlEn;

  /// The admin who last saved it (Firebase Auth user ID).
  final String? updatedBy;

  Map<String, dynamic> toMap() {
    return {
      'khutbahTime': khutbahTime,
      'salahTime': salahTime,
      'locationName': locationName,
      'locationNote': locationNote,
      'khutbahNote': khutbahNote,
      'notices': notices,
      'khutbahUrlTr': khutbahUrlTr,
      'khutbahUrlEn': khutbahUrlEn,
      'updatedBy': updatedBy,
    };
  }

  JumuahInfo copyWith({String? updatedBy}) {
    return JumuahInfo(
      khutbahTime: khutbahTime,
      salahTime: salahTime,
      locationName: locationName,
      locationNote: locationNote,
      khutbahNote: khutbahNote,
      notices: notices,
      khutbahUrlTr: khutbahUrlTr,
      khutbahUrlEn: khutbahUrlEn,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }
}
