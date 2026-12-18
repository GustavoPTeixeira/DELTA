import 'package:cloud_firestore/cloud_firestore.dart';

/// Where the student stopped reading a text: users/{uid}/reading/{id}
/// (BL-09, 9e). One document per text, so reading it again overwrites it.
class ReadingPositionModel {
  final String subjectId;
  final String textId;
  final String textTitle;

  /// 0.0 at the top, 1.0 at the end: a share of the text, not pixels, so it
  /// works on any screen and text size. The chip shows it as "Lendo · 38%".
  final double progress;

  /// Set by the server when saved; null until then.
  final DateTime? updatedAt;

  const ReadingPositionModel({
    required this.subjectId,
    required this.textId,
    required this.textTitle,
    required this.progress,
    this.updatedAt,
  });

  /// Identifies the text across subjects, like AttemptModel.textKey.
  String get textKey => '$subjectId/$textId';

  /// The document ID, e.g. "lingua-portuguesa__nova-lingua-brasileira".
  /// Firestore IDs can't contain "/", and the rules check this format.
  static String idFor(String subjectId, String textId) =>
      '${subjectId}__$textId';

  factory ReadingPositionModel.fromMap(Map<String, dynamic> map) {
    return ReadingPositionModel(
      subjectId: map['subjectId'] as String? ?? '',
      textId: map['textId'] as String? ?? '',
      textTitle: map['textTitle'] as String? ?? '',
      // A whole 1 (from the rules tests or the console) is still a number.
      progress: ((map['progress'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}
