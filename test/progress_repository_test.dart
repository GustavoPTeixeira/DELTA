import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:delta_app/models/attempt_model.dart';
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
}
