import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:delta_app/models/subject_model.dart';
import 'package:delta_app/screens/subject_texts_screen.dart';
import 'package:delta_app/screens/progress_screen.dart';
import 'package:delta_app/screens/reading_screen.dart';
import 'package:delta_app/screens/subjects_screen.dart';
import 'package:delta_app/services/content_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/student_services.dart';

/// Fails the first time the subjects are loaded, then works: like a phone
/// that was offline and got its connection back.
class FlakyContentRepository extends ContentRepository {
  FlakyContentRepository({required super.firestore});

  int attempts = 0;

  @override
  Stream<List<SubjectModel>> watchSubjects() {
    attempts++;
    if (attempts == 1) return Stream.error(ContentOfflineException());
    return super.watchSubjects();
  }
}

void main() {
  late FakeFirebaseFirestore firestore;
  late ContentRepository repository;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    repository = ContentRepository(firestore: firestore);

    final subjects = firestore.collection('subjects');
    // Saved out of order on purpose: the screen must sort by `order`.
    await subjects.doc('matematica').set({'name': 'Matemática', 'order': 8});
    await subjects.doc('artes').set({'name': 'Artes', 'order': 1});
    await subjects.doc('lingua-portuguesa').set({
      'name': 'Língua Portuguesa',
      'order': 7,
    });

    final texts = subjects.doc('lingua-portuguesa').collection('texts');
    await texts.doc('nova-lingua-brasileira').set({
      'title': 'Nova língua brasileira',
      'body': 'Embora várias línguas sejam faladas no Brasil...',
      'author': 'Valentina Leite',
      'source': 'Ciência Hoje das Crianças',
      'year': 2015,
      'readingTimeMin': 3,
      'order': 1,
      'status': 'published',
    });
    await texts.doc('rascunho').set({
      'title': 'Texto em rascunho',
      'body': '...',
      'author': 'Autora',
      'source': 'Fonte',
      'order': 2,
      'status': 'draft',
    });
  });

  Future<void> openSubjects(WidgetTester tester, ContentRepository repo) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SubjectsScreen(
          services: fakeStudentServices(firestore, content: repo),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Matérias from Firestore (BL-08)', () {
    testWidgets('TC01: lists the subjects in order', (tester) async {
      await openSubjects(tester, repository);

      final top = [
        'Artes',
        'Língua Portuguesa',
        'Matemática',
      ].map((name) => tester.getTopLeft(find.text(name)).dy).toList();
      expect(top, orderedEquals([...top]..sort()));
    });

    testWidgets('TC11: an error shows a retry, and retrying loads the list', (
      tester,
    ) async {
      final flaky = FlakyContentRepository(firestore: firestore);
      await openSubjects(tester, flaky);

      expect(
        find.text(
          'Não foi possível carregar as matérias. Verifique sua conexão.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();

      expect(find.text('Língua Portuguesa'), findsOneWidget);
      expect(flaky.attempts, 2);
    });
  });

  testWidgets(
    '"Meu progresso" on Matérias opens the Progresso screen (BL-09)',
    (tester) async {
      await openSubjects(tester, repository);

      await tester.tap(find.byTooltip('Meu progresso'));
      await tester.pumpAndSettle();

      expect(find.byType(ProgressScreen), findsOneWidget);
    },
  );

  group('Textos da matéria (BL-08)', () {
    testWidgets('TC03: shows published texts with their credit', (
      tester,
    ) async {
      await openSubjects(tester, repository);
      await tester.tap(find.text('Língua Portuguesa'));
      await tester.pumpAndSettle();

      expect(find.byType(SubjectTextsScreen), findsOneWidget);
      expect(find.text('Nova língua brasileira'), findsOneWidget);
      expect(
        find.textContaining(
          'Valentina Leite · Ciência Hoje das Crianças, 2015',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('3 min de leitura'), findsOneWidget);
      expect(find.text('Texto em rascunho'), findsNothing);
    });

    testWidgets('TC10: a subject without texts shows the empty state', (
      tester,
    ) async {
      await openSubjects(tester, repository);
      await tester.tap(find.text('Artes'));
      await tester.pumpAndSettle();

      expect(
        find.text('Nenhum texto cadastrado nesta matéria ainda.'),
        findsOneWidget,
      );
    });
  });

  group('progress on the screens (BL-09, 9d)', () {
    setUp(() async {
      // Ana's profile (for the weekly goal) and a second published text.
      await firestore.collection('users').doc('ana').set({'name': 'Ana'});
      await firestore
          .collection('subjects/lingua-portuguesa/texts')
          .doc('outro-texto')
          .set({
            'title': 'Outro texto',
            'body': '...',
            'author': 'Autora',
            'source': 'Fonte',
            'readingTimeMin': 2,
            'order': 3,
            'status': 'published',
          });
      // This week: 2 attempts on "Nova língua brasileira" (best 4/5) and
      // 1 in Matemática. 30 + 40 + 50 = 120 points, 2 different texts.
      final attempts = firestore.collection('users/ana/attempts');
      for (final (subjectId, textId, correct) in [
        ('lingua-portuguesa', 'nova-lingua-brasileira', 3),
        ('lingua-portuguesa', 'nova-lingua-brasileira', 4),
        ('matematica', 'geometria', 5),
      ]) {
        await attempts.add({
          'subjectId': subjectId,
          'textId': textId,
          'textTitle': textId,
          'correct': correct,
          'total': 5,
          'answers': [0, 0, 0, 0, 0],
          'pointsEarned': correct * 10,
          'finishedAt': Timestamp.now(),
        });
      }
    });

    testWidgets('the points card shows points, level and the way to the next', (
      tester,
    ) async {
      await openSubjects(tester, repository);

      expect(find.text('120 pontos'), findsOneWidget);
      expect(find.text('Nível 1 · Faísca'), findsOneWidget);
      expect(find.text('Faltam 80 pontos para Feixe'), findsOneWidget);
    });

    testWidgets('Scenario 3: the weekly goal shows progress and can change', (
      tester,
    ) async {
      await openSubjects(tester, repository);
      expect(find.text('Meta da semana: 2 de 3 textos'), findsOneWidget);

      await tester.tap(find.text('Alterar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('5'));
      await tester.pumpAndSettle();

      expect(find.text('Meta da semana: 2 de 5 textos'), findsOneWidget);
      final ana = await firestore.collection('users').doc('ana').get();
      expect(ana.data()!['weeklyGoal'], 5);
    });

    testWidgets('tapping the points card opens Meu progresso', (tester) async {
      await openSubjects(tester, repository);

      await tester.tap(find.text('120 pontos'));
      await tester.pumpAndSettle();

      expect(find.byType(ProgressScreen), findsOneWidget);
    });

    testWidgets('TC14: each subject shows "N de M lidos"', (tester) async {
      await openSubjects(tester, repository);

      expect(find.text('1 de 2 lidos'), findsOneWidget); // Língua Portuguesa
      expect(
        find.text('Nenhum texto ainda'),
        findsNWidgets(2),
      ); // Artes, Matemática
    });

    testWidgets('texts show the best score ("✓ 4/5") or "Novo"', (
      tester,
    ) async {
      await openSubjects(tester, repository);
      await tester.tap(find.text('Língua Portuguesa'));
      await tester.pumpAndSettle();

      expect(find.text('✓ 4/5'), findsOneWidget); // the best of 3/5 and 4/5
      expect(find.text('Novo'), findsOneWidget); // "Outro texto"
    });
  });

  group('"Continue lendo" (BL-09, 9e)', () {
    // Saves a reading position, as the reading screen would.
    Future<void> stoppedAt(String textId, double progress, int day) {
      return firestore
          .collection('users/ana/reading')
          .doc('lingua-portuguesa__$textId')
          .set({
            'subjectId': 'lingua-portuguesa',
            'textId': textId,
            'textTitle': textId == 'outro-texto' ? 'Outro texto' : textId,
            'progress': progress,
            'updatedAt': Timestamp.fromDate(DateTime(2026, 12, day)),
          });
    }

    Future<void> answered(String textId, int correct) {
      return firestore.collection('users/ana/attempts').add({
        'subjectId': 'lingua-portuguesa',
        'textId': textId,
        'textTitle': textId,
        'correct': correct,
        'total': 5,
        'answers': [0, 0, 0, 0, 0],
        'pointsEarned': correct * 10,
        'finishedAt': Timestamp.now(),
      });
    }

    setUp(() async {
      await firestore.collection('users').doc('ana').set({'name': 'Ana'});
      await firestore
          .collection('subjects/lingua-portuguesa/texts')
          .doc('outro-texto')
          .set({
            'title': 'Outro texto',
            'body': '...',
            'author': 'Autora',
            'source': 'Fonte',
            'readingTimeMin': 2,
            'order': 3,
            'status': 'published',
          });
      // "Outro texto" was left at 38%. "Nova língua brasileira" was read
      // later, but it was answered (4/5), so it isn't in progress.
      await stoppedAt('outro-texto', 0.38, 17);
      await stoppedAt('nova-lingua-brasileira', 1.0, 18);
      await answered('nova-lingua-brasileira', 4);
    });

    testWidgets('TC13: shows the last text in progress, not an answered one', (
      tester,
    ) async {
      await openSubjects(tester, repository);

      expect(find.text('Continue lendo'), findsOneWidget);
      expect(find.text('Outro texto · Língua Portuguesa'), findsOneWidget);
      expect(find.text('38%'), findsOneWidget);
    });

    testWidgets('TC13: opens at the saved position; back goes to its texts', (
      tester,
    ) async {
      await openSubjects(tester, repository);

      await tester.tap(find.text('Continue lendo'));
      await tester.pumpAndSettle();

      final reading = tester.widget<ReadingScreen>(find.byType(ReadingScreen));
      expect(reading.text.title, 'Outro texto');
      expect(reading.startAt, 0.38);

      // The subject's texts are underneath, so "Voltar aos textos" works.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(SubjectTextsScreen), findsOneWidget);
    });

    testWidgets('TC13: the card disappears once the text is answered', (
      tester,
    ) async {
      await answered('outro-texto', 5);
      await openSubjects(tester, repository);

      expect(find.text('Continue lendo'), findsNothing);
    });

    testWidgets('a text that cannot be opened shows a message', (tester) async {
      // The most recent position is for a text that no longer exists.
      await stoppedAt('apagado', 0.5, 19);
      await openSubjects(tester, repository);

      await tester.tap(find.text('Continue lendo'));
      await tester.pumpAndSettle();

      expect(find.text('Não foi possível abrir o texto.'), findsOneWidget);
      expect(find.byType(ReadingScreen), findsNothing);
    });

    testWidgets('a text in progress shows "Lendo · 38%" and reopens there', (
      tester,
    ) async {
      await openSubjects(tester, repository);
      await tester.tap(find.text('Língua Portuguesa'));
      await tester.pumpAndSettle();

      expect(find.text('Lendo · 38%'), findsOneWidget);
      expect(find.text('✓ 4/5'), findsOneWidget); // answered: the score wins

      await tester.tap(find.text('Outro texto'));
      await tester.pumpAndSettle();
      final reading = tester.widget<ReadingScreen>(find.byType(ReadingScreen));
      expect(reading.startAt, 0.38);
    });

    testWidgets('an answered text opens at the top, to read again', (
      tester,
    ) async {
      await openSubjects(tester, repository);
      await tester.tap(find.text('Língua Portuguesa'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Nova língua brasileira'));
      await tester.pumpAndSettle();
      final reading = tester.widget<ReadingScreen>(find.byType(ReadingScreen));
      expect(reading.startAt, 0);
    });
  });
}
