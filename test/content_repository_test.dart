import 'package:delta_app/services/content_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late ContentRepository repository;

  Map<String, dynamic> text(String title, int order, String status) => {
    'title': title,
    'body': 'Texto.',
    'author': 'Autora',
    'source': 'Fonte',
    'order': order,
    'status': status,
  };

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    repository = ContentRepository(firestore: firestore);

    final subjects = firestore.collection('subjects');
    await subjects.doc('matematica').set({'name': 'Matemática', 'order': 8});
    await subjects.doc('artes').set({'name': 'Artes', 'order': 1});
    await subjects.doc('lingua-portuguesa').set({
      'name': 'Língua Portuguesa',
      'order': 7,
    });

    final texts = subjects.doc('lingua-portuguesa').collection('texts');
    await texts.doc('segundo').set(text('Segundo', 2, 'published'));
    await texts.doc('primeiro').set(text('Primeiro', 1, 'published'));
    await texts.doc('rascunho').set(text('Rascunho', 0, 'draft'));

    final questions = texts.doc('primeiro').collection('questions');
    for (final order in [3, 1, 2]) {
      await questions.doc('q$order').set({
        'order': order,
        'statement': 'Questão $order',
        'options': ['A', 'B', 'C', 'D', 'E'],
        'correctOptionIndex': 0,
      });
    }
  });

  test('watchSubjects lists the subjects by order', () async {
    final subjects = await repository.watchSubjects().first;
    expect(subjects.map((s) => s.id), [
      'artes',
      'lingua-portuguesa',
      'matematica',
    ]);
  });

  test('watchTexts lists only published texts, by order', () async {
    final texts = await repository.watchTexts('lingua-portuguesa').first;
    expect(texts.map((t) => t.title), ['Primeiro', 'Segundo']);
    expect(texts.every((t) => t.subjectId == 'lingua-portuguesa'), isTrue);
  });

  test('watchTexts of a subject with no texts is an empty list', () async {
    expect(await repository.watchTexts('artes').first, isEmpty);
  });

  test('getText returns the text, or null when it does not exist', () async {
    final text = await repository.getText('lingua-portuguesa', 'primeiro');
    expect(text?.title, 'Primeiro');
    expect(await repository.getText('lingua-portuguesa', 'nao-existe'), isNull);
  });

  test('getQuestions returns the questions by order', () async {
    final questions = await repository.getQuestions(
      'lingua-portuguesa',
      'primeiro',
    );
    expect(questions.map((q) => q.statement), [
      'Questão 1',
      'Questão 2',
      'Questão 3',
    ]);
  });

  test('BL-12: getQuestions leaves out incomplete questions', () async {
    // A teacher may save a question halfway, and the rules can't check
    // every question when the text is published.
    final questions = firestore
        .collection('subjects')
        .doc('lingua-portuguesa')
        .collection('texts')
        .doc('primeiro')
        .collection('questions');
    await questions.doc('q4').set({
      'order': 4,
      'statement': 'Questão 4',
      'options': ['A', 'B', 'C', 'D', 'E'],
      'correctOptionIndex': -1,
    });
    await questions.doc('q5').set({
      'order': 5,
      'statement': '',
      'options': ['A', 'B', 'C', 'D', 'E'],
      'correctOptionIndex': 0,
    });

    final shown = await repository.getQuestions(
      'lingua-portuguesa',
      'primeiro',
    );
    expect(shown.map((q) => q.statement), [
      'Questão 1',
      'Questão 2',
      'Questão 3',
    ]);
  });
}
