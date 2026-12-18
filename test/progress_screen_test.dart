import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:delta_app/models/attempt_model.dart';
import 'package:delta_app/screens/progress_screen.dart';
import 'package:delta_app/screens/result_screen.dart';
import 'package:delta_app/services/progress_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/student_services.dart';

/// Fails the first time the history is loaded, then works.
class FlakyProgressRepository extends ProgressRepository {
  FlakyProgressRepository({required super.firestore});

  int loads = 0;

  @override
  Stream<List<AttemptModel>> watchAttempts(String uid) {
    loads++;
    if (loads == 1) return Stream.error(Exception('offline'));
    return super.watchAttempts(uid);
  }
}

void main() {
  late FakeFirebaseFirestore firestore;

  setUp(() => firestore = FakeFirebaseFirestore());

  /// Saves an attempt for 'ana' as the app would (with a fixed date).
  Future<void> addAttempt(
    String textId,
    String title,
    int correct,
    DateTime finishedAt,
  ) {
    return firestore.collection('users/ana/attempts').add({
      'subjectId': 'lingua-portuguesa',
      'textId': textId,
      'textTitle': title,
      'correct': correct,
      'total': 5,
      'answers': [for (var i = 0; i < 5; i++) i < correct ? 0 : 1],
      'pointsEarned': correct * 10,
      'finishedAt': Timestamp.fromDate(finishedAt),
    });
  }

  Future<int> attemptCount() async =>
      (await firestore.collection('users/ana/attempts').get()).size;

  Future<void> openProgress(
    WidgetTester tester, {
    ProgressRepository? progress,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ProgressScreen(
          services: fakeStudentServices(firestore, progress: progress),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Scenario 4: the summary shows points, texts read and days in a row',
    (tester) async {
      final today = DateTime.now();
      await addAttempt('texto-a', 'Texto A', 4, today);
      await addAttempt('texto-a', 'Texto A', 5, today);
      await addAttempt('texto-b', 'Texto B', 3, today);

      await openProgress(tester);

      expect(find.text('120'), findsOneWidget); // 40 + 50 + 30 points
      expect(find.text('2'), findsOneWidget); // texts A and B
      expect(find.text('1'), findsOneWidget); // today only
      expect(find.text('textos lidos'), findsOneWidget);
      expect(find.text('dia seguido'), findsOneWidget);
    },
  );

  testWidgets('TC12: 340 points is level 2, 40% of the way to Prisma', (
    tester,
  ) async {
    // 7 texts with 340 points in total.
    final day = DateTime(2026, 12, 1);
    for (final (i, correct) in [5, 5, 5, 5, 5, 5, 4].indexed) {
      await addAttempt('texto-$i', 'Texto $i', correct, day);
    }

    await openProgress(tester);

    expect(find.text('Nível 2 · Feixe'), findsOneWidget);
    expect(find.text('Faltam 210 pontos para Prisma'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, closeTo(0.4, 0.0001));
  });

  testWidgets('at the last level there is nothing left to reach', (
    tester,
  ) async {
    final day = DateTime(2026, 12, 1);
    for (var i = 0; i < 21; i++) {
      await addAttempt('texto-$i', 'Texto $i', 5, day); // 1050 points
    }

    await openProgress(tester);

    expect(find.text('Nível 4 · Espectro'), findsOneWidget);
    expect(find.text('Você chegou ao último nível!'), findsOneWidget);
  });

  testWidgets(
    'TC07: the history shows the newest first, with date, grade and points',
    (tester) async {
      await addAttempt('texto-a', 'Texto antigo', 3, DateTime(2026, 12, 10));
      await addAttempt('texto-b', 'Texto novo', 4, DateTime(2026, 12, 15));

      await openProgress(tester);

      final newTop = tester.getTopLeft(find.text('Texto novo')).dy;
      final oldTop = tester.getTopLeft(find.text('Texto antigo')).dy;
      expect(newTop, lessThan(oldTop));
      expect(
        find.text('15/12/2026 · 4/5 · Nota 8,0 · +40 pontos'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'tapping a past attempt opens its result without saving a new one',
    (tester) async {
      final questions = firestore.collection(
        'subjects/lingua-portuguesa/texts/texto-a/questions',
      );
      for (var i = 1; i <= 5; i++) {
        await questions.doc('q$i').set({
          'order': i,
          'statement': 'Questão $i',
          'options': ['A', 'B', 'C', 'D', 'E'],
          'correctOptionIndex': 0,
        });
      }
      await addAttempt('texto-a', 'Texto A', 4, DateTime(2026, 12, 15));

      await openProgress(tester);
      await tester.tap(find.text('Texto A'));
      await tester.pumpAndSettle();

      expect(find.byType(ResultScreen), findsOneWidget);
      expect(find.text('4/5'), findsOneWidget);
      expect(find.text('Refazer'), findsNothing); // review only
      expect(await attemptCount(), 1);
    },
  );

  testWidgets('BL-20 TC06: a past attempt shows the questions as drawn', (
    tester,
  ) async {
    // A bank of 8: the right answer, "certa N", is written first (A).
    final questions = firestore.collection(
      'subjects/lingua-portuguesa/texts/texto-a/questions',
    );
    for (var i = 1; i <= 8; i++) {
      await questions.doc('q$i').set({
        'order': i,
        'statement': 'Questão $i',
        'options': ['certa $i', 'errada 1', 'errada 2', 'errada 3', 'errada 4'],
        'correctOptionIndex': 0,
      });
    }
    // Drawn: q7, q2, q5, q1, q8. In q2 the alternatives were shown as
    // "34120": A was "errada 3" and E was "certa 2". The student chose A.
    await firestore.collection('users/ana/attempts').add({
      'subjectId': 'lingua-portuguesa',
      'textId': 'texto-a',
      'textTitle': 'Texto A',
      'correct': 4,
      'total': 5,
      'answers': [2, 0, 0, 0, 0],
      'questionIds': ['q7', 'q2', 'q5', 'q1', 'q8'],
      'optionOrders': ['12034', '34120', '01234', '01234', '01234'],
      'pointsEarned': 40,
      'finishedAt': Timestamp.fromDate(DateTime(2026, 12, 18)),
    });

    await openProgress(tester);
    await tester.tap(find.text('Texto A'));
    await tester.pumpAndSettle();

    expect(find.text('1. Questão 7'), findsOneWidget);
    expect(find.text('2. Questão 2'), findsOneWidget);
    expect(find.text('4/5'), findsOneWidget);

    await tester.ensureVisible(find.text('Rever ›'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rever ›'));
    await tester.pumpAndSettle();

    expect(find.text('Sua resposta: A) errada 3'), findsOneWidget);
    expect(find.text('Resposta certa: E) certa 2'), findsOneWidget);
  });

  testWidgets('without attempts, a friendly message', (tester) async {
    await openProgress(tester);

    expect(find.text('0'), findsNWidgets(3));
    expect(
      find.text('Você ainda não respondeu nenhum questionário.'),
      findsOneWidget,
    );
  });

  testWidgets('a loading error shows a retry, and retrying loads it', (
    tester,
  ) async {
    final flaky = FlakyProgressRepository(firestore: firestore);
    await addAttempt('texto-a', 'Texto A', 4, DateTime(2026, 12, 15));

    await openProgress(tester, progress: flaky);
    expect(find.text('Tentar novamente'), findsOneWidget);

    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.text('Texto A'), findsOneWidget);
    expect(flaky.loads, 2);
  });
}
