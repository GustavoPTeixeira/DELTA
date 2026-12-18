import 'dart:math';

import '../models/attempt_model.dart';
import '../models/question_model.dart';

/// RF5: every quiz has 5 questions, drawn from the text's bank (BL-20).
const questionsPerQuiz = 5;

/// The state of one quiz attempt (BL-08, RF5). Plain Dart with no screen,
/// so the rules are easy to test; the screen only calls these methods and
/// redraws.
class QuizSession {
  /// The questions as the student sees them: since BL-20, drawn from the
  /// bank and with the alternatives in the order shown.
  final List<QuestionModel> questions;

  /// For each question, the original index of each alternative shown, from
  /// A to E (BL-20). Without a draw, the order as written: [0, 1, 2, 3, 4].
  final List<List<int>> optionOrders;

  /// The confirmed answer for each question (null while unanswered).
  final List<int?> answers;

  int index = 0;
  int? selected;
  bool confirmed = false;

  QuizSession(this.questions, {List<List<int>>? optionOrders})
    : optionOrders =
          optionOrders ??
          [
            for (final question in questions)
              List.generate(question.options.length, (i) => i),
          ],
      answers = List<int?>.filled(questions.length, null);

  /// A new attempt (BL-20): [count] questions drawn at random from the
  /// [bank], each with its alternatives shuffled. Every attempt draws again,
  /// "Refazer" included. Tests pass a [random] with a fixed seed.
  factory QuizSession.draw(
    List<QuestionModel> bank, {
    Random? random,
    int count = questionsPerQuiz,
  }) {
    final rng = random ?? Random();
    final drawn = ([...bank]..shuffle(rng)).take(count).toList();
    final orders = [
      for (final question in drawn)
        List.generate(question.options.length, (i) => i)..shuffle(rng),
    ];
    return QuizSession([
      for (final (i, question) in drawn.indexed)
        question.withOptionOrder(orders[i]),
    ], optionOrders: orders);
  }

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

  /// What the attempt saves (BL-20): the ids in the order shown…
  List<String> get questionIds => [
    for (final question in questions) question.id,
  ];

  /// …and each order of the alternatives as a short string, e.g. "20413".
  List<String> get encodedOptionOrders => [
    for (final order in optionOrders) order.join(),
  ];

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

/// Reads an order of the alternatives saved as "20413" (BL-20). Refuses
/// anything that isn't an order of all [optionCount] alternatives.
List<int> decodeOptionOrder(String code, int optionCount) {
  final order = [for (final char in code.split('')) int.tryParse(char) ?? -1];
  final everyOne = [for (var i = 0; i < optionCount; i++) i];
  if (order.length != optionCount || !order.toSet().containsAll(everyOne)) {
    throw FormatException('Not an order of $optionCount alternatives', code);
  }
  return order;
}

/// The questions of a saved attempt as the student saw them (BL-20), for
/// the review on Meu progresso. Throws if a drawn question is no longer in
/// the bank or an order can't be read.
List<QuestionModel> questionsAsShown(
  List<QuestionModel> bank,
  AttemptModel attempt,
) {
  // Before BL-20 the quiz showed the first questions in order, as written.
  if (attempt.questionIds.isEmpty) {
    return bank.take(attempt.answers.length).toList();
  }
  final byId = {for (final question in bank) question.id: question};
  final shown = <QuestionModel>[];
  for (final (i, id) in attempt.questionIds.indexed) {
    final question = byId[id];
    if (question == null) {
      throw StateError('Question $id is no longer in the bank');
    }
    final order = decodeOptionOrder(
      attempt.optionOrders[i],
      question.options.length,
    );
    shown.add(question.withOptionOrder(order));
  }
  return shown;
}
