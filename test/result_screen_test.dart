import 'dart:math';

import 'package:delta_app/logic/quiz_session.dart';
import 'package:delta_app/models/question_model.dart';
import 'package:delta_app/models/text_model.dart';
import 'package:delta_app/models/attempt_model.dart';
import 'package:delta_app/screens/result_screen.dart';
import 'package:delta_app/services/progress_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/student_services.dart';

/// Fails the first save, then works: like a write the server refused once.
class FailingOnceProgressRepository extends ProgressRepository {
  FailingOnceProgressRepository({required super.firestore});

  int saves = 0;

  @override
  Future<void> saveAttempt(String uid, AttemptModel attempt) {
    saves++;
    if (saves == 1) return Future.error(Exception('permission-denied'));
    return super.saveAttempt(uid, attempt);
  }
}

void main() {
  late FakeFirebaseFirestore firestore;

  setUp(() => firestore = FakeFirebaseFirestore());

  Future<List<Map<String, dynamic>>> savedAttempts() async {
    final snapshot = await firestore.collection('users/ana/attempts').get();
    return snapshot.docs.map((doc) => doc.data()).toList();
  }

  const text = TextModel(
    id: 'nova-lingua-brasileira',
    subjectId: 'lingua-portuguesa',
    title: 'Nova língua brasileira',
    body: 'Texto.',
    author: 'Valentina Leite',
    source: 'Ciência Hoje das Crianças',
    readingTimeMin: 3,
    order: 1,
    status: 'published',
  );
  // Correct letters: B, D, A, C, E.
  const correct = [1, 3, 0, 2, 4];
  final questions = [
    for (var i = 0; i < 5; i++)
      QuestionModel(
        id: 'q${i + 1}',
        order: i + 1,
        statement: 'Enunciado da questão ${i + 1}',
        options: [for (final l in 'ABCDE'.split('')) 'Alternativa $l${i + 1}'],
        correctOptionIndex: correct[i],
        explanation: 'Explicação da questão ${i + 1}.',
      ),
  ];

  /// A finished quiz with the given choices (one per question).
  QuizSession finished(List<int> choices) {
    final session = QuizSession(questions);
    for (final choice in choices) {
      session
        ..select(choice)
        ..confirm();
      if (!session.isLast) session.next();
    }
    return session;
  }

  Future<void> openResult(
    WidgetTester tester,
    QuizSession session, {
    ProgressRepository? progress,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ResultScreen(
          session: session,
          text: text,
          subjectName: 'Língua Portuguesa',
          services: fakeStudentServices(firestore, progress: progress),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('saving the attempt (BL-09)', () {
    testWidgets('TC01: opening the result saves the attempt', (tester) async {
      await openResult(tester, finished([1, 3, 0, 2, 0]));

      final attempts = await savedAttempts();
      expect(attempts, hasLength(1));
      expect(attempts.single, containsPair('subjectId', 'lingua-portuguesa'));
      expect(attempts.single, containsPair('textId', 'nova-lingua-brasileira'));
      expect(
        attempts.single,
        containsPair('textTitle', 'Nova língua brasileira'),
      );
      expect(attempts.single, containsPair('correct', 4));
      expect(attempts.single, containsPair('total', 5));
      expect(attempts.single, containsPair('answers', [1, 3, 0, 2, 0]));
      expect(attempts.single, containsPair('pointsEarned', 40));
    });

    testWidgets('BL-20 TC05: saves the drawn questions and their order', (
      tester,
    ) async {
      final session = QuizSession.draw(questions, random: Random(8));
      for (var i = 0; i < 5; i++) {
        session
          ..select(0) // always the A shown
          ..confirm();
        if (!session.isLast) session.next();
      }

      await openResult(tester, session);

      final saved = (await savedAttempts()).single;
      expect(saved['questionIds'], session.questionIds);
      expect(saved['optionOrders'], session.encodedOptionOrders);
      expect(saved['answers'], [0, 0, 0, 0, 0]); // the letters shown
    });

    testWidgets('Scenario 1: the result shows the points earned', (
      tester,
    ) async {
      await openResult(tester, finished([1, 3, 0, 2, 0]));

      expect(find.text('+40 pontos'), findsOneWidget);
    });

    testWidgets('a failed save shows a warning, and retrying saves it', (
      tester,
    ) async {
      final failingOnce = FailingOnceProgressRepository(firestore: firestore);
      await openResult(
        tester,
        finished([1, 3, 0, 2, 0]),
        progress: failingOnce,
      );

      expect(
        find.text('Não foi possível salvar seu resultado.'),
        findsOneWidget,
      );
      expect(await savedAttempts(), isEmpty);

      await tester.ensureVisible(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();

      expect(find.text('Não foi possível salvar seu resultado.'), findsNothing);
      expect(await savedAttempts(), hasLength(1));
    });
  });

  testWidgets('TC08: 4 of 5 shows "4/5", "Nota 8,0" and "Mandou bem"', (
    tester,
  ) async {
    // The last answer is wrong (A instead of E).
    await openResult(tester, finished([1, 3, 0, 2, 0]));

    expect(find.text('Mandou bem'), findsOneWidget);
    expect(find.text('4/5'), findsOneWidget);
    expect(find.text('Nota 8,0'), findsOneWidget);
  });

  testWidgets('3 of 5 shows "Bom trabalho" and "Nota 6,0"', (tester) async {
    await openResult(tester, finished([1, 3, 0, 0, 0]));

    expect(find.text('Bom trabalho'), findsOneWidget);
    expect(find.text('Nota 6,0'), findsOneWidget);
  });

  testWidgets(
    'the review lists the 5 questions; only wrong ones have "Rever"',
    (tester) async {
      await openResult(tester, finished([1, 3, 0, 2, 0]));

      for (var i = 1; i <= 5; i++) {
        expect(find.text('$i. Enunciado da questão $i'), findsOneWidget);
      }
      expect(find.byIcon(Icons.check_circle), findsNWidgets(4));
      expect(find.byIcon(Icons.cancel), findsOneWidget);
      expect(find.text('Rever ›'), findsOneWidget);
    },
  );

  testWidgets(
    'TC18: "Rever" shows the answer, the right one and the explanation',
    (tester) async {
      await openResult(tester, finished([1, 3, 0, 2, 0]));

      // The screen is taller than the test window: scroll to it first.
      await tester.ensureVisible(find.text('Rever ›'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rever ›'));
      await tester.pumpAndSettle();

      expect(find.text('Sua resposta: A) Alternativa A5'), findsOneWidget);
      expect(find.text('Resposta certa: E) Alternativa E5'), findsOneWidget);
      expect(find.text('Explicação da questão 5.'), findsOneWidget);
    },
  );

  testWidgets('without a next text, the main button goes back to the texts', (
    tester,
  ) async {
    await openResult(tester, finished([1, 3, 0, 2, 4]));

    expect(find.text('Voltar aos textos'), findsOneWidget);
    expect(find.text('Próximo texto'), findsNothing);
    expect(find.text('Refazer'), findsOneWidget);
    expect(find.text('Voltar às matérias'), findsOneWidget);
  });
}
