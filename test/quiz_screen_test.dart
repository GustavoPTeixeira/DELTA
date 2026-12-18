import 'dart:math';

import 'package:delta_app/logic/quiz_session.dart';
import 'package:delta_app/models/question_model.dart';
import 'package:delta_app/models/text_model.dart';
import 'package:delta_app/screens/quiz_screen.dart';
import 'package:delta_app/screens/result_screen.dart';
import 'package:delta_app/services/content_repository.dart';
import 'package:delta_app/services/student_services.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/student_services.dart';

/// Fails the first time the questions are loaded, then works.
class FlakyQuestionsRepository extends ContentRepository {
  FlakyQuestionsRepository({required super.firestore});

  int attempts = 0;

  @override
  Future<List<QuestionModel>> getQuestions(String subjectId, String textId) {
    attempts++;
    if (attempts == 1) return Future.error(Exception('offline'));
    return super.getQuestions(subjectId, textId);
  }
}

void main() {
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
  // Correct letters: B, D, A, C, E (like the real content).
  const correct = [1, 3, 0, 2, 4];

  late FakeFirebaseFirestore firestore;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    final questions = firestore
        .collection('subjects/lingua-portuguesa/texts')
        .doc('nova-lingua-brasileira')
        .collection('questions');
    for (var i = 0; i < 5; i++) {
      await questions.doc('q${i + 1}').set({
        'order': i + 1,
        'statement': 'Enunciado da questão ${i + 1}',
        'options': [
          for (final l in 'ABCDE'.split('')) 'Alternativa $l${i + 1}',
        ],
        'correctOptionIndex': correct[i],
        'explanation': 'Explicação da questão ${i + 1}.',
      });
    }
  });

  /// Opens the quiz on top of another screen, like the app does.
  Future<void> openQuiz(
    WidgetTester tester, {
    ContentRepository? repo,
    QuizStarter? newQuiz,
  }) async {
    final services = fakeStudentServices(
      firestore,
      content: repo,
      newQuiz: newQuiz,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => QuizScreen(
                      text: text,
                      subjectName: 'Língua Portuguesa',
                      services: services,
                    ),
                  ),
                ),
                child: const Text('Abrir questionário'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir questionário'));
    await tester.pumpAndSettle();
  }

  ElevatedButton mainButton(WidgetTester tester) =>
      tester.widget<ElevatedButton>(find.byType(ElevatedButton));

  /// Chooses an alternative by its letter (A–E) and confirms it.
  Future<void> answer(WidgetTester tester, int option) async {
    await tester.tap(find.text('ABCDE'[option]));
    await tester.pump();
    await tester.tap(find.text('Confirmar resposta'));
    await tester.pump();
  }

  testWidgets('Scenario 3: shows "Questão 1 de 5" and 5 alternatives A–E', (
    tester,
  ) async {
    await openQuiz(tester);

    expect(find.text('Questão 1 de 5'), findsOneWidget);
    expect(find.text('Enunciado da questão 1'), findsOneWidget);
    for (final letter in 'ABCDE'.split('')) {
      expect(find.text(letter), findsOneWidget);
      expect(find.text('Alternativa ${letter}1'), findsOneWidget);
    }
  });

  testWidgets('TC07: "Confirmar resposta" is disabled until a choice', (
    tester,
  ) async {
    await openQuiz(tester);
    expect(mainButton(tester).onPressed, isNull);

    await tester.tap(find.text('C'));
    await tester.pump();
    expect(mainButton(tester).onPressed, isNotNull);
  });

  testWidgets(
    'TC17: a wrong answer shows the sentence, ✕ and the explanation',
    (tester) async {
      await openQuiz(tester);
      await answer(tester, 0); // correct is B

      expect(find.text('Quase! A resposta certa é a B.'), findsOneWidget);
      expect(find.byIcon(Icons.cancel), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.text('Explicação da questão 1.'), findsOneWidget);
      expect(find.text('Próxima questão'), findsOneWidget);
    },
  );

  testWidgets('a right answer shows "Boa! +10 pontos" and ✓ (BL-09)', (
    tester,
  ) async {
    await openQuiz(tester);
    await answer(tester, 1);

    expect(find.text('Boa! +10 pontos'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byIcon(Icons.cancel), findsNothing);
  });

  testWidgets('answering all 5 leads to the result: 4 of 5', (tester) async {
    await openQuiz(tester);
    for (var i = 0; i < 5; i++) {
      // The last one is wrong on purpose.
      await answer(tester, i < 4 ? correct[i] : 0);
      await tester.tap(find.text(i < 4 ? 'Próxima questão' : 'Ver resultado'));
      await tester.pumpAndSettle();
    }

    expect(find.byType(ResultScreen), findsOneWidget);
    expect(find.text('4/5'), findsOneWidget);
    expect(find.text('Nota 8,0'), findsOneWidget);
  });

  testWidgets('leaving mid-quiz asks first; "Continuar respondendo" stays', (
    tester,
  ) async {
    await openQuiz(tester);
    await answer(tester, 1);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Sair do questionário?'), findsOneWidget);

    await tester.tap(find.text('Continuar respondendo'));
    await tester.pumpAndSettle();
    expect(find.byType(QuizScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sair'));
    await tester.pumpAndSettle();
    expect(find.byType(QuizScreen), findsNothing);
  });

  testWidgets('a loading error shows a retry, and retrying loads the quiz', (
    tester,
  ) async {
    final flaky = FlakyQuestionsRepository(firestore: firestore);
    await openQuiz(tester, repo: flaky);

    expect(find.text('Tentar novamente'), findsOneWidget);
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();

    expect(find.text('Questão 1 de 5'), findsOneWidget);
    expect(flaky.attempts, 2);
  });

  testWidgets('a text without questions says so', (tester) async {
    await openQuiz(
      tester,
      repo: ContentRepository(firestore: FakeFirebaseFirestore()),
    );

    expect(find.text('Este texto ainda não tem questões.'), findsOneWidget);
  });

  group('drawn questions and shuffled alternatives (BL-20)', () {
    // The same seed always draws the same quiz, so the test knows what the
    // student sees.
    QuizSession seeded(List<QuestionModel> bank) =>
        QuizSession.draw(bank, random: Random(7));

    testWidgets('TC04: after shuffling, the feedback names the letter shown', (
      tester,
    ) async {
      final bank = await ContentRepository(firestore: firestore)
          .getQuestions('lingua-portuguesa', 'nova-lingua-brasileira');
      final shown = seeded(bank).questions.first;
      final original = bank.firstWhere((q) => q.id == shown.id);
      // The seed moves the right answer away from its original letter.
      expect(shown.correctOptionIndex, isNot(original.correctOptionIndex));

      await openQuiz(tester, newQuiz: seeded);
      expect(find.text(shown.statement), findsOneWidget);
      final wrong = shown.correctOptionIndex == 0 ? 1 : 0;
      await answer(tester, wrong);

      final letter = 'ABCDE'[shown.correctOptionIndex];
      expect(find.text('Quase! A resposta certa é a $letter.'), findsOneWidget);
    });

    testWidgets('Scenario 2: "Refazer" starts a new draw', (tester) async {
      var draws = 0;
      await openQuiz(
        tester,
        newQuiz: (bank) {
          draws++;
          return QuizSession(bank);
        },
      );
      for (var i = 0; i < 5; i++) {
        await answer(tester, correct[i]);
        await tester.tap(
          find.text(i < 4 ? 'Próxima questão' : 'Ver resultado'),
        );
        await tester.pumpAndSettle();
      }
      expect(draws, 1);

      await tester.ensureVisible(find.text('Refazer'));
      await tester.tap(find.text('Refazer'));
      await tester.pumpAndSettle();

      expect(find.byType(QuizScreen), findsOneWidget);
      expect(draws, 2);
    });
  });
}
