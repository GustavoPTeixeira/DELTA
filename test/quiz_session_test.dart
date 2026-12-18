import 'dart:math';

import 'package:delta_app/logic/quiz_session.dart';
import 'package:delta_app/models/attempt_model.dart';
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

  // BL-20: a bank of 8 questions. In each one the right answer, "certa N",
  // is written first (A), so the tests can follow it after shuffling.
  final bank = [
    for (var i = 1; i <= 8; i++)
      QuestionModel(
        id: 'q$i',
        order: i,
        statement: 'Questão $i',
        options: ['certa $i', 'errada 1', 'errada 2', 'errada 3', 'errada 4'],
        correctOptionIndex: 0,
      ),
  ];

  group('QuizSession.draw (BL-20)', () {
    test('TC01: draws 5 different questions from the bank', () {
      final session = QuizSession.draw(bank, random: Random(1));

      expect(session.questions, hasLength(questionsPerQuiz));
      expect(session.questionIds.toSet(), hasLength(5));
      expect(bank.map((q) => q.id), containsAll(session.questionIds));
    });

    test('TC02: another seed gives another draw; the same seed, the same', () {
      final first = QuizSession.draw(bank, random: Random(1)).questionIds;
      final second = QuizSession.draw(bank, random: Random(2)).questionIds;
      final again = QuizSession.draw(bank, random: Random(1)).questionIds;

      expect(second, isNot(first));
      expect(again, first);
    });

    test('TC03: the alternatives are shuffled and the answer follows', () {
      final session = QuizSession.draw(bank, random: Random(3));

      expect(session.encodedOptionOrders, isNot(everyElement('01234')));
      for (final question in session.questions) {
        final number = question.id.substring(1);
        expect(question.options[question.correctOptionIndex], 'certa $number');
      }
    });

    test('TC07: a bank of exactly 5 shows all 5, in random order', () {
      final five = bank.take(5).toList();
      final session = QuizSession.draw(five, random: Random(4));

      expect(session.questionIds.toSet(), {'q1', 'q2', 'q3', 'q4', 'q5'});
      expect(session.questionIds, isNot(['q1', 'q2', 'q3', 'q4', 'q5']));
    });

    test('a bank with fewer than 5 shows what there is', () {
      final session = QuizSession.draw(
        bank.take(3).toList(),
        random: Random(5),
      );
      expect(session.questions, hasLength(3));
    });

    test('without a draw, the questions and alternatives keep their order', () {
      final session = QuizSession(questions);

      expect(session.questionIds, ['q1', 'q2', 'q3']);
      expect(session.encodedOptionOrders, everyElement('01234'));
    });
  });

  group('decodeOptionOrder (BL-20)', () {
    test('"20413": A showed the original 2, B the original 0, and so on', () {
      expect(decodeOptionOrder('20413', 5), [2, 0, 4, 1, 3]);
    });

    test('refuses anything that is not an order of the 5 alternatives', () {
      expect(() => decodeOptionOrder('2041', 5), throwsFormatException);
      expect(() => decodeOptionOrder('20411', 5), throwsFormatException);
      expect(() => decodeOptionOrder('2041x', 5), throwsFormatException);
    });
  });

  group('questionsAsShown (BL-20)', () {
    AttemptModel savedAttempt({
      List<String> questionIds = const [],
      List<String> optionOrders = const [],
    }) => AttemptModel(
      subjectId: 'lingua-portuguesa',
      textId: 'nova-lingua-brasileira',
      textTitle: 'Nova língua brasileira',
      correct: 0,
      total: 5,
      answers: const [0, 0, 0, 0, 0],
      pointsEarned: 0,
      questionIds: questionIds,
      optionOrders: optionOrders,
    );

    test('TC06: rebuilds the questions as the student saw them', () {
      final session = QuizSession.draw(bank, random: Random(6));
      final saved = savedAttempt(
        questionIds: session.questionIds,
        optionOrders: session.encodedOptionOrders,
      );

      final shown = questionsAsShown(bank, saved);

      expect(shown.map((q) => q.id), session.questionIds);
      for (final (i, question) in shown.indexed) {
        expect(question.options, session.questions[i].options);
        expect(
          question.correctOptionIndex,
          session.questions[i].correctOptionIndex,
        );
      }
    });

    test('before BL-20: the first questions of the bank, as written', () {
      final shown = questionsAsShown(bank, savedAttempt());

      expect(shown.map((q) => q.id), ['q1', 'q2', 'q3', 'q4', 'q5']);
      expect(shown.first.options.first, 'certa 1');
    });

    test('a drawn question removed from the bank cannot be rebuilt', () {
      final saved = savedAttempt(
        questionIds: ['q1', 'q2', 'q3', 'q4', 'q9'],
        optionOrders: List.filled(5, '01234'),
      );

      expect(() => questionsAsShown(bank, saved), throwsStateError);
    });
  });
}
