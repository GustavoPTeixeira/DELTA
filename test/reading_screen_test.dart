import 'package:delta_app/models/text_model.dart';
import 'package:delta_app/screens/quiz_screen.dart';
import 'package:delta_app/screens/reading_screen.dart';
import 'package:delta_app/services/content_repository.dart';
import 'package:delta_app/services/reading_store.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Long enough to need scrolling on the 800×600 test screen.
  final longParagraphs = List.generate(
    8,
    (i) =>
        'Parágrafo ${i + 1}. Embora várias línguas sejam faladas no Brasil, '
        'nosso idioma oficial é o português. Nossa pronúncia é tão distinta '
        'que há quem diga até que parece uma língua diferente. Vamos com calma.',
  );

  TextModel textWith(List<String> paragraphs) => TextModel(
    id: 'nova-lingua-brasileira',
    subjectId: 'lingua-portuguesa',
    title: 'Nova língua brasileira',
    body: paragraphs.join('\n\n'),
    author: 'Valentina Leite',
    source: 'Ciência Hoje das Crianças',
    year: 2015,
    readingTimeMin: 3,
    order: 1,
    status: 'published',
  );

  Future<void> openReading(WidgetTester tester, TextModel text) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingScreen(
          text: text,
          subjectName: 'Língua Portuguesa',
          readingStore: ReadingStore(userId: 'ana'),
          contentRepository: ContentRepository(
            firestore: FakeFirebaseFirestore(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  ElevatedButton quizButton(WidgetTester tester) =>
      tester.widget<ElevatedButton>(find.byType(ElevatedButton));

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Scenario 1: shows the title, the credit and every paragraph', (
    tester,
  ) async {
    await openReading(tester, textWith(longParagraphs));

    expect(find.text('Nova língua brasileira'), findsOneWidget);
    expect(
      find.text('Valentina Leite · Ciência Hoje das Crianças, 2015 · 3 min'),
      findsOneWidget,
    );
    for (final paragraph in longParagraphs) {
      expect(find.text(paragraph), findsOneWidget);
    }
  });

  testWidgets('TC04: the quiz is locked until the end of the text', (
    tester,
  ) async {
    final text = textWith(longParagraphs);
    await openReading(tester, text);

    expect(find.text('Leia até o fim para liberar'), findsOneWidget);
    expect(quizButton(tester).onPressed, isNull);
    expect(find.textContaining('% lido · cerca de'), findsOneWidget);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -5000),
    );
    await tester.pumpAndSettle();

    expect(find.text('Responder questionário'), findsOneWidget);
    expect(quizButton(tester).onPressed, isNotNull);
    expect(await ReadingStore(userId: 'ana').isUnlocked(text), isTrue);
  });

  testWidgets('TC05: a text that fits on the screen starts unlocked', (
    tester,
  ) async {
    await openReading(tester, textWith(['Um parágrafo curto.']));

    expect(find.text('Responder questionário'), findsOneWidget);
    expect(quizButton(tester).onPressed, isNotNull);
  });

  testWidgets('TC06: a text unlocked before opens unlocked', (tester) async {
    SharedPreferences.setMockInitialValues({
      'reading.ana.unlocked.lingua-portuguesa/nova-lingua-brasileira': true,
    });
    await openReading(tester, textWith(longParagraphs));

    expect(find.text('Responder questionário'), findsOneWidget);
  });

  testWidgets('TC16: "Aa" changes the text size and keeps it on reopen', (
    tester,
  ) async {
    final text = textWith(longParagraphs);
    double paragraphSize() =>
        tester.widget<Text>(find.text(longParagraphs.first)).style!.fontSize!;

    await openReading(tester, text);
    final medium = paragraphSize();

    await tester.tap(find.byTooltip('Tamanho do texto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grande'));
    await tester.pumpAndSettle();
    expect(paragraphSize(), greaterThan(medium));

    // Reopen the screen: the choice is still there.
    await tester.pumpWidget(const SizedBox());
    await openReading(tester, text);
    expect(paragraphSize(), greaterThan(medium));
  });

  testWidgets('"Responder questionário" opens the quiz', (tester) async {
    await openReading(tester, textWith(['Um parágrafo curto.']));

    await tester.tap(find.text('Responder questionário'));
    await tester.pumpAndSettle();

    expect(find.byType(QuizScreen), findsOneWidget);
  });
}
