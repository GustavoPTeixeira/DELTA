import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:delta_app/models/attempt_model.dart';
import 'package:delta_app/models/reading_position_model.dart';
import 'package:delta_app/models/text_model.dart';
import 'package:delta_app/services/progress_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late ProgressRepository repository;

  const attempt = AttemptModel(
    subjectId: 'lingua-portuguesa',
    textId: 'nova-lingua-brasileira',
    textTitle: 'Nova língua brasileira',
    correct: 4,
    total: 5,
    answers: [1, 3, 0, 2, 0],
    pointsEarned: 40,
  );

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = ProgressRepository(firestore: firestore);
  });

  group('AttemptModel (BL-09)', () {
    test('reads every field, with finishedAt as a date', () {
      final finished = DateTime(2026, 12, 16, 10);
      final model = AttemptModel.fromMap({
        ...attempt.toMap(),
        'finishedAt': Timestamp.fromDate(finished),
      }, 'a1');

      expect(model.id, 'a1');
      expect(model.correct, 4);
      expect(model.answers, [1, 3, 0, 2, 0]);
      expect(model.finishedAt, finished);
    });

    test('toMap has no id and no finishedAt (the server sets the time)', () {
      expect(attempt.toMap().keys, isNot(contains('id')));
      expect(attempt.toMap().keys, isNot(contains('finishedAt')));
    });

    test('BL-20: keeps the drawn questions and the alternative orders', () {
      const drawn = AttemptModel(
        subjectId: 'lingua-portuguesa',
        textId: 'nova-lingua-brasileira',
        textTitle: 'Nova língua brasileira',
        correct: 4,
        total: 5,
        answers: [1, 3, 0, 2, 0],
        pointsEarned: 40,
        questionIds: ['q7', 'q2', 'q5', 'q1', 'q8'],
        optionOrders: ['20413', '01234', '43210', '12340', '30142'],
      );

      final map = drawn.toMap();
      expect(map['questionIds'], ['q7', 'q2', 'q5', 'q1', 'q8']);
      expect(map['optionOrders'], [
        '20413',
        '01234',
        '43210',
        '12340',
        '30142',
      ]);

      final read = AttemptModel.fromMap(map, 'a2');
      expect(read.questionIds, drawn.questionIds);
      expect(read.optionOrders, drawn.optionOrders);
    });

    test('an attempt from before BL-20 has no drawn questions', () {
      final old = attempt.toMap()
        ..remove('questionIds')
        ..remove('optionOrders');

      final read = AttemptModel.fromMap(old, 'a0');
      expect(read.questionIds, isEmpty);
      expect(read.optionOrders, isEmpty);
    });
  });

  group('ProgressRepository (BL-09)', () {
    test('saveAttempt writes the attempt with the server time', () async {
      await repository.saveAttempt('ana', attempt);

      final saved = await firestore.collection('users/ana/attempts').get();
      expect(saved.docs, hasLength(1));
      expect(saved.docs.single.data()['pointsEarned'], 40);
      expect(saved.docs.single.data()['finishedAt'], isA<Timestamp>());
    });

    test('TC07: watchAttempts lists the newest first', () async {
      final attempts = firestore.collection('users/ana/attempts');
      for (final (id, day) in [('a', 14), ('c', 16), ('b', 15)]) {
        await attempts.doc(id).set({
          ...attempt.toMap(),
          'finishedAt': Timestamp.fromDate(DateTime(2026, 12, day)),
        });
      }

      final list = await repository.watchAttempts('ana').first;
      expect(list.map((a) => a.id), ['c', 'b', 'a']);
    });

    test(
      'watchWeeklyGoal is 3 by default, then follows the saved goal',
      () async {
        await firestore.collection('users').doc('ana').set({'name': 'Ana'});
        final goals = <int>[];
        final subscription = repository
            .watchWeeklyGoal('ana')
            .listen(goals.add);

        await pumpEventQueue();
        await repository.setWeeklyGoal('ana', 5);
        await pumpEventQueue();

        expect(goals.first, 3);
        expect(goals.last, 5);
        await subscription.cancel();
      },
    );

    test('setWeeklyGoal saves a goal from 1 to 7', () async {
      await firestore.collection('users').doc('ana').set({'name': 'Ana'});

      await repository.setWeeklyGoal('ana', 5);

      final user = await firestore.collection('users').doc('ana').get();
      expect(user.data()!['weeklyGoal'], 5);
    });

    test('TC05: setWeeklyGoal refuses 0 and 8 without writing', () async {
      await firestore.collection('users').doc('ana').set({'name': 'Ana'});

      expect(() => repository.setWeeklyGoal('ana', 0), throwsArgumentError);
      expect(() => repository.setWeeklyGoal('ana', 8), throwsArgumentError);
      final user = await firestore.collection('users').doc('ana').get();
      expect(user.data()!.containsKey('weeklyGoal'), isFalse);
    });
  });

  group('ReadingPositionModel (BL-09, 9e)', () {
    test('reads every field, with updatedAt as a date', () {
      final updated = DateTime(2026, 12, 18, 9);
      final model = ReadingPositionModel.fromMap({
        'subjectId': 'lingua-portuguesa',
        'textId': 'nova-lingua-brasileira',
        'textTitle': 'Nova língua brasileira',
        'progress': 0.38,
        'updatedAt': Timestamp.fromDate(updated),
      });

      expect(model.textKey, 'lingua-portuguesa/nova-lingua-brasileira');
      expect(model.progress, 0.38);
      expect(model.updatedAt, updated);
    });

    test('a progress saved as a whole number (1) is read as 1.0', () {
      final model = ReadingPositionModel.fromMap({'progress': 1});
      expect(model.progress, 1.0);
    });

    test('the document ID joins the subject and the text', () {
      expect(
        ReadingPositionModel.idFor(
          'lingua-portuguesa',
          'nova-lingua-brasileira',
        ),
        'lingua-portuguesa__nova-lingua-brasileira',
      );
    });
  });

  group('Reading position (BL-09, 9e)', () {
    const text = TextModel(
      id: 'nova-lingua-brasileira',
      subjectId: 'lingua-portuguesa',
      title: 'Nova língua brasileira',
      body: 'Primeiro parágrafo.',
      author: 'Valentina Leite',
      source: 'Ciência Hoje das Crianças',
      readingTimeMin: 3,
      order: 1,
      status: 'published',
    );

    test(
      'saveReadingPosition keeps one document per text, with the server time',
      () async {
        await repository.saveReadingPosition('ana', text, 0.38);
        await repository.saveReadingPosition('ana', text, 0.75);

        final saved = await firestore.collection('users/ana/reading').get();
        expect(saved.docs, hasLength(1));
        expect(
          saved.docs.single.id,
          'lingua-portuguesa__nova-lingua-brasileira',
        );
        expect(saved.docs.single.data()['progress'], 0.75);
        expect(saved.docs.single.data()['textTitle'], 'Nova língua brasileira');
        expect(saved.docs.single.data()['updatedAt'], isA<Timestamp>());
      },
    );

    test('watchReading lists the most recent first', () async {
      final reading = firestore.collection('users/ana/reading');
      for (final (textId, day) in [('a', 14), ('c', 16), ('b', 15)]) {
        await reading.doc('lingua-portuguesa__$textId').set({
          'subjectId': 'lingua-portuguesa',
          'textId': textId,
          'textTitle': 'Texto $textId',
          'progress': 0.5,
          'updatedAt': Timestamp.fromDate(DateTime(2026, 12, day)),
        });
      }

      final list = await repository.watchReading('ana').first;
      expect(list.map((p) => p.textId), ['c', 'b', 'a']);
    });
  });
}
