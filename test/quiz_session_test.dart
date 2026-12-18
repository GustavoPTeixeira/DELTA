import 'package:delta_app/logic/quiz_session.dart';
import 'package:delta_app/models/question_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Correct answers: B, D, A.
  final questions = [
    for (final (i, correct) in [(1, 1), (2, 3), (3, 0)])
      QuestionModel(
        id: 'q$i',
        order: i,
        statement: 'Questão $i',
        options: const ['A', 'B', 'C', 'D', 'E'],
        correctOptionIndex: correct,
      ),
  ];

  group('QuizSession (BL-08)', () {
    test('TC07: cannot confirm before choosing an alternative', () {
      final session = QuizSession(questions);

      expect(session.canConfirm, isFalse);
      session.confirm();
      expect(session.confirmed, isFalse);

      session.select(2);
      expect(session.canConfirm, isTrue);
    });

    test('the answer cannot change after confirming', () {
      final session = QuizSession(questions)
        ..select(0)
        ..confirm()
        ..select(1);

      expect(session.selected, 0);
      expect(session.canConfirm, isFalse);
    });

    test('knows whether the last answer was right and the correct letter', () {
      final session = QuizSession(questions)
        ..select(3)
        ..confirm();

      expect(session.lastAnswerCorrect, isFalse);
      expect(session.correctLetter, 'B');
    });

    test('moves to the next question only after confirming', () {
      final session = QuizSession(questions);
      session.next();
      expect(session.index, 0);

      session
        ..select(1)
        ..confirm()
        ..next();
      expect(session.index, 1);
      expect(session.selected, isNull);
      expect(session.confirmed, isFalse);
    });

    test('counts the correct answers to the end', () {
      final session = QuizSession(questions);
      for (final choice in [1, 0, 0]) {
        session
          ..select(choice)
          ..confirm();
        if (!session.isLast) session.next();
      }

      expect(session.isLast, isTrue);
      expect(session.correctCount, 2);
      expect(session.answers, [1, 0, 0]);
    });

    test('has started once anything was chosen', () {
      final session = QuizSession(questions);
      expect(session.started, isFalse);
      session.select(4);
      expect(session.started, isTrue);
    });
  });

  group('QuizSession.review (BL-09, 9c)', () {
    test('rebuilds a finished quiz from the saved answers', () {
      final session = QuizSession.review(questions, [1, 0, 0]);

      expect(session.answers, [1, 0, 0]);
      expect(session.correctCount, 2);
      expect(session.isCorrectAt(1), isFalse);
      expect(session.confirmed, isTrue);
    });

    test('a saved -1 (no answer) is read back as no answer', () {
      final session = QuizSession.review(questions, [1, -1, 0]);

      expect(session.answers, [1, null, 0]);
      expect(session.correctCount, 2);
    });
  });
}
