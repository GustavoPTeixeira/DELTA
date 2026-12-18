import '../models/question_model.dart';

/// The state of one quiz attempt (BL-08, RF5). Plain Dart with no screen,
/// so the rules are easy to test; the screen only calls these methods and
/// redraws.
class QuizSession {
  final List<QuestionModel> questions;

  /// The confirmed answer for each question (null while unanswered).
  final List<int?> answers;

  int index = 0;
  int? selected;
  bool confirmed = false;

  QuizSession(this.questions)
    : answers = List<int?>.filled(questions.length, null);

  /// A finished quiz rebuilt from a saved attempt, to review it on the
  /// Progresso screen (BL-09). A saved -1 means "no answer".
  factory QuizSession.review(List<QuestionModel> questions, List<int> saved) {
    final session = QuizSession(questions);
    for (var i = 0; i < questions.length && i < saved.length; i++) {
      session.answers[i] = saved[i] < 0 ? null : saved[i];
    }
    if (questions.isNotEmpty) session.index = questions.length - 1;
    session.confirmed = true;
    return session;
  }

  QuestionModel get current => questions[index];

  /// TC07: an alternative must be chosen first.
  bool get canConfirm => selected != null && !confirmed;

  bool get isLast => index == questions.length - 1;

  /// Anything chosen yet? Used to ask before leaving mid-quiz.
  bool get started => index > 0 || selected != null || confirmed;

  bool isCorrectAt(int i) => answers[i] == questions[i].correctOptionIndex;

  bool get lastAnswerCorrect => isCorrectAt(index);

  int get correctCount =>
      [for (var i = 0; i < questions.length; i++) i].where(isCorrectAt).length;

  /// "B" for index 1.
  static String letter(int option) => String.fromCharCode(65 + option);

  String get correctLetter => letter(current.correctOptionIndex);

  /// The answer can't change after confirming.
  void select(int option) {
    if (!confirmed) selected = option;
  }

  void confirm() {
    if (!canConfirm) return;
    answers[index] = selected;
    confirmed = true;
  }

  void next() {
    if (!confirmed || isLast) return;
    index++;
    selected = null;
    confirmed = false;
  }
}
