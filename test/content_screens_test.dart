import 'package:delta_app/models/subject_model.dart';
import 'package:delta_app/screens/subject_texts_screen.dart';
import 'package:delta_app/screens/progress_screen.dart';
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
}
