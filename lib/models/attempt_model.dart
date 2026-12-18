import 'package:cloud_firestore/cloud_firestore.dart';

/// One finished quiz: users/{uid}/attempts/{id} (BL-09).
///
/// Written once when the result screen opens; it can't be edited or deleted
/// (Firestore rules), so the history is reliable for the teacher too.
class AttemptModel {
  final String id;
  final String subjectId;
  final String textId;
  final String textTitle;
  final int correct;
  final int total;

  /// The chosen alternative for each question (0 = A … 4 = E).
  final List<int> answers;

  /// Always correct × 10; the rules refuse anything else.
  final int pointsEarned;

  /// Set by the server when saved; null until then.
  final DateTime? finishedAt;

  const AttemptModel({
    this.id = '',
    required this.subjectId,
    required this.textId,
    required this.textTitle,
    required this.correct,
    required this.total,
    required this.answers,
    required this.pointsEarned,
    this.finishedAt,
  });

  /// Identifies the text across subjects, e.g. "lingua-portuguesa/nova-lingua-brasileira".
  String get textKey => '$subjectId/$textId';

  factory AttemptModel.fromMap(Map<String, dynamic> map, String documentId) {
    return AttemptModel(
      id: documentId,
      subjectId: map['subjectId'] as String? ?? '',
      textId: map['textId'] as String? ?? '',
      textTitle: map['textTitle'] as String? ?? '',
      correct: (map['correct'] as num?)?.toInt() ?? 0,
      total: (map['total'] as num?)?.toInt() ?? 0,
      answers: [
        for (final answer in map['answers'] as List? ?? [])
          (answer as num).toInt(),
      ],
      pointsEarned: (map['pointsEarned'] as num?)?.toInt() ?? 0,
      finishedAt: (map['finishedAt'] as Timestamp?)?.toDate(),
    );
  }

  /// Without id (it's the document ID) and finishedAt (the server sets it).
  Map<String, dynamic> toMap() => {
    'subjectId': subjectId,
    'textId': textId,
    'textTitle': textTitle,
    'correct': correct,
    'total': total,
    'answers': answers,
    'pointsEarned': pointsEarned,
  };
}
