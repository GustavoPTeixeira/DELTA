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

  /// The chosen alternative for each question, as shown (0 = A … 4 = E).
  final List<int> answers;

  /// BL-20: the ids of the drawn questions, in the order shown. Empty in
  /// attempts from before BL-20, when the quiz showed the first 5 in order.
  final List<String> questionIds;

  /// BL-20: for each question, the order of the alternatives shown, as a
  /// short string: "20413" means A showed the original alternative 2, B the
  /// original 0, and so on (Firestore has no lists inside lists).
  final List<String> optionOrders;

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
    this.questionIds = const [],
    this.optionOrders = const [],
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
      questionIds: List<String>.from(map['questionIds'] as List? ?? []),
      optionOrders: List<String>.from(map['optionOrders'] as List? ?? []),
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
    'questionIds': questionIds,
    'optionOrders': optionOrders,
    'pointsEarned': pointsEarned,
  };
}
