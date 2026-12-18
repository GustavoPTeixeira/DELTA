// The whole student path, like a manual test (BL-08, TC02):
// Matérias → Textos → Leitura → Questionário → Resultado.
import 'package:delta_app/screens/quiz_screen.dart';
import 'package:delta_app/screens/reading_screen.dart';
import 'package:delta_app/screens/subject_texts_screen.dart';
import 'package:delta_app/screens/subjects_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/student_services.dart';

void main() {
  late FakeFirebaseFirestore firestore;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    firestore = FakeFirebaseFirestore();
    final subjects = firestore.collection('subjects');
    await subjects.doc('lingua-portuguesa').set({
      'name': 'Língua Portuguesa',
      'order': 7,
    });

    final texts = subjects.doc('lingua-portuguesa').collection('texts');
    // Two short texts: they fit on the screen, so the quiz starts unlocked.
    for (final (order, id, title) in [
      (1, 'texto-um', 'Texto um'),
      (2, 'texto-dois', 'Texto dois'),
    ]) {
      await texts.doc(id).set({
        'title': title,
        'body': 'Um parágrafo curto do $title.',
        'author': 'Autora',
        'source': 'Fonte',
        'readingTimeMin': 1,
        'order': order,
        'status': 'published',
      });
      for (var i = 1; i <= 5; i++) {
        await texts.doc(id).collection('questions').doc('q$i').set({
          'order': i,
          'statement': '$title: questão $i',
          'options': [for (final l in 'ABCDE'.split('')) 'Opção $l'],
          'correctOptionIndex': 0,
        });
      }
    }
  });

  Future<void> openApp(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SubjectsScreen(services: fakeStudentServices(firestore)),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Scrolls to the button if needed (like a student would), then taps it.
  Future<void> tapAndSettle(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  /// From Matérias to the result of a text, answering everything with A
  /// (always right here).
  Future<void> readAndAnswer(WidgetTester tester, String title) async {
    await tapAndSettle(tester, title);
    await tapAndSettle(tester, 'Responder questionário');
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.text('A'));
      await tester.pump();
      await tapAndSettle(tester, 'Confirmar resposta');
      await tapAndSettle(tester, i < 4 ? 'Próxima questão' : 'Ver resultado');
    }
  }

  testWidgets('TC02: subject → text → reading → quiz → result → next text', (
    tester,
  ) async {
    await openApp(tester);
    await tapAndSettle(tester, 'Língua Portuguesa');
    await readAndAnswer(tester, 'Texto um');

    expect(find.text('Mandou bem'), findsOneWidget);
    expect(find.text('Nota 10,0'), findsOneWidget);

    await tapAndSettle(tester, 'Próximo texto');
    expect(find.byType(ReadingScreen), findsOneWidget);
    expect(find.text('Um parágrafo curto do Texto dois.'), findsOneWidget);

    // Going back from the next text returns to the subject's text list.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SubjectTextsScreen), findsOneWidget);
  });

  testWidgets('on the last text, "Voltar aos textos" returns to the list', (
    tester,
  ) async {
    await openApp(tester);
    await tapAndSettle(tester, 'Língua Portuguesa');
    await readAndAnswer(tester, 'Texto dois');

    expect(find.text('Próximo texto'), findsNothing);
    await tapAndSettle(tester, 'Voltar aos textos');
    expect(find.byType(SubjectTextsScreen), findsOneWidget);
  });

  testWidgets('"Refazer" starts the same quiz again', (tester) async {
    await openApp(tester);
    await tapAndSettle(tester, 'Língua Portuguesa');
    await readAndAnswer(tester, 'Texto um');

    await tapAndSettle(tester, 'Refazer');
    expect(find.byType(QuizScreen), findsOneWidget);
    expect(find.text('Questão 1 de 5'), findsOneWidget);
    expect(find.text('Texto um: questão 1'), findsOneWidget);
  });

  testWidgets('"Voltar às matérias" goes back to the subjects', (tester) async {
    await openApp(tester);
    await tapAndSettle(tester, 'Língua Portuguesa');
    await readAndAnswer(tester, 'Texto um');

    await tapAndSettle(tester, 'Voltar às matérias');
    expect(find.byType(SubjectsScreen), findsOneWidget);
    expect(find.byType(SubjectTextsScreen), findsNothing);
  });

  group('saving attempts (BL-09)', () {
    Future<int> attemptCount() async =>
        (await firestore.collection('users/ana/attempts').get()).size;

    testWidgets('TC02: "Refazer" and finishing again saves two attempts', (
      tester,
    ) async {
      await openApp(tester);
      await tapAndSettle(tester, 'Língua Portuguesa');
      await readAndAnswer(tester, 'Texto um');
      expect(await attemptCount(), 1);

      await tapAndSettle(tester, 'Refazer');
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.text('A'));
        await tester.pump();
        await tapAndSettle(tester, 'Confirmar resposta');
        await tapAndSettle(tester, i < 4 ? 'Próxima questão' : 'Ver resultado');
      }
      expect(await attemptCount(), 2);
    });

    testWidgets('TC03: leaving mid-quiz saves nothing', (tester) async {
      await openApp(tester);
      await tapAndSettle(tester, 'Língua Portuguesa');
      await tapAndSettle(tester, 'Texto um');
      await tapAndSettle(tester, 'Responder questionário');
      await tester.tap(find.text('A'));
      await tester.pump();
      await tapAndSettle(tester, 'Confirmar resposta');

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapAndSettle(tester, 'Sair');

      expect(find.byType(ReadingScreen), findsOneWidget);
      expect(await attemptCount(), 0);
    });
  });
}
