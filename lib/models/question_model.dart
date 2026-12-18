/// A quiz question: subjects/{s}/texts/{t}/questions/{id} (BL-08, RF5).
///
/// RF5: 5 objective alternatives (A–E) with exactly one correct; the
/// Firestore rules refuse any other number of alternatives.
class QuestionModel {
  final String id;
  final int order;
  final String statement;
  final List<String> options;
  final int correctOptionIndex;
  final String? explanation;

  const QuestionModel({
    required this.id,
    this.order = 0,
    required this.statement,
    required this.options,
    required this.correctOptionIndex,
    this.explanation,
  });

  /// The same question with the alternatives in the order shown (BL-20).
  /// [shown] lists the original index of each alternative from A to E, so
  /// [2, 0, 4, 1, 3] shows the original C as A. The right answer follows
  /// its alternative.
  QuestionModel withOptionOrder(List<int> shown) {
    return QuestionModel(
      id: id,
      order: order,
      statement: statement,
      options: [for (final original in shown) options[original]],
      correctOptionIndex: shown.indexOf(correctOptionIndex),
      explanation: explanation,
    );
  }

  /// The id is the document ID, so it isn't stored as a field.
  Map<String, dynamic> toMap() {
    return {
      'order': order,
      'statement': statement,
      'options': options,
      'correctOptionIndex': correctOptionIndex,
      if (explanation != null) 'explanation': explanation,
    };
  }

  factory QuestionModel.fromMap(Map<String, dynamic> map, String documentId) {
    return QuestionModel(
      id: documentId,
      order: (map['order'] as num?)?.toInt() ?? 0,
      statement: map['statement'] as String? ?? '',
      options: List<String>.from(map['options'] as List? ?? []),
      correctOptionIndex: map['correctOptionIndex'] as int? ?? 0,
      explanation: map['explanation'] as String?,
    );
  }
}
