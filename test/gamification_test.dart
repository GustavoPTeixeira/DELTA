import 'package:delta_app/logic/gamification.dart';
import 'package:delta_app/models/attempt_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('points (BL-09, TC10)', () {
    test('10 points per right answer', () {
      expect(pointsFor(0), 0);
      expect(pointsFor(4), 40);
      expect(pointsFor(5), 50);
    });
  });

  group('levels (BL-09, TC04)', () {
    test('each level starts at its minimum', () {
      expect(levelFor(0).name, 'Faísca');
      expect(levelFor(199).name, 'Faísca');
      expect(levelFor(200).name, 'Feixe');
      expect(levelFor(549).name, 'Feixe');
      expect(levelFor(550).name, 'Prisma');
      expect(levelFor(999).name, 'Prisma');
      expect(levelFor(1000).name, 'Espectro');
      expect(levelFor(5000).name, 'Espectro');
    });

    test('Scenario 2: 520 + 40 points reaches "Nível 3 · Prisma"', () {
      final level = levelFor(520 + pointsFor(4));
      expect(level.number, 3);
      expect(level.name, 'Prisma');
    });

    test('TC12: 340 points is 40% of the way from Feixe to Prisma', () {
      expect(nextLevelFor(340)?.name, 'Prisma');
      expect(pointsToNextLevel(340), 210);
      expect(progressToNextLevel(340), closeTo(0.4, 0.0001));
    });

    test('the last level has nothing left to reach', () {
      expect(nextLevelFor(1200), isNull);
      expect(pointsToNextLevel(1200), 0);
      expect(progressToNextLevel(1200), 1.0);
    });
  });

  group('streakDays (BL-09)', () {
    final now = DateTime(2026, 12, 16, 15); // a Wednesday afternoon
    DateTime daysAgo(int days, [int hour = 10]) =>
        DateTime(now.year, now.month, now.day - days, hour);

    test('no attempts: 0', () {
      expect(streakDays([], now), 0);
    });

    test('today and the two days before: 3', () {
      expect(streakDays([daysAgo(0), daysAgo(1), daysAgo(2)], now), 3);
    });

    test('several attempts on the same day count once', () {
      expect(streakDays([daysAgo(0, 9), daysAgo(0, 20), daysAgo(1)], now), 2);
    });

    test('nothing yet today: the streak is still alive from yesterday', () {
      expect(streakDays([daysAgo(1), daysAgo(2)], now), 2);
    });

    test('TC06: a day without attempts restarts the streak at 1', () {
      expect(streakDays([daysAgo(0), daysAgo(2), daysAgo(3)], now), 1);
    });

    test('nothing today or yesterday: 0', () {
      expect(streakDays([daysAgo(2), daysAgo(3)], now), 0);
    });
  });

  group('textsThisWeek (BL-09, weekly goal)', () {
    // 2026-12-16 is a Wednesday; the week started on Monday 2026-12-14.
    final now = DateTime(2026, 12, 16, 15);
    AttemptModel attempt(String textId, DateTime finishedAt) => AttemptModel(
      subjectId: 'lingua-portuguesa',
      textId: textId,
      textTitle: textId,
      correct: 5,
      total: 5,
      answers: const [0, 0, 0, 0, 0],
      pointsEarned: 50,
      finishedAt: finishedAt,
    );

    test('counts different texts finished since Monday', () {
      final attempts = [
        attempt('texto-a', DateTime(2026, 12, 14, 8)), // Monday
        attempt('texto-a', DateTime(2026, 12, 15, 8)), // the same text again
        attempt('texto-b', DateTime(2026, 12, 16, 8)), // today
        attempt('texto-c', DateTime(2026, 12, 13, 23)), // Sunday: last week
      ];
      expect(textsThisWeek(attempts, now), 2);
    });
  });

  group('totals for the Progresso screen (BL-09, 9c)', () {
    AttemptModel attempt(String textId, int points) => AttemptModel(
      subjectId: 'lingua-portuguesa',
      textId: textId,
      textTitle: textId,
      correct: points ~/ 10,
      total: 5,
      answers: const [0, 0, 0, 0, 0],
      pointsEarned: points,
    );

    test('totalPoints adds up every attempt', () {
      expect(totalPoints([]), 0);
      expect(
        totalPoints([attempt('a', 40), attempt('a', 50), attempt('b', 30)]),
        120,
      );
    });

    test('textsRead counts each text once, however many attempts', () {
      expect(textsRead([]), 0);
      expect(
        textsRead([attempt('a', 40), attempt('a', 50), attempt('b', 30)]),
        2,
      );
    });
  });

  group('progress on the screens (BL-09, 9d)', () {
    AttemptModel attempt(String subjectId, String textId, int correct) =>
        AttemptModel(
          subjectId: subjectId,
          textId: textId,
          textTitle: textId,
          correct: correct,
          total: 5,
          answers: const [0, 0, 0, 0, 0],
          pointsEarned: correct * 10,
        );

    test('bestAttemptByText keeps the best score of each text', () {
      final best = bestAttemptByText([
        attempt('lingua-portuguesa', 'a', 3),
        attempt('lingua-portuguesa', 'a', 4),
        attempt('lingua-portuguesa', 'a', 2),
        attempt('matematica', 'b', 5),
      ]);

      expect(
        best.keys,
        unorderedEquals(['lingua-portuguesa/a', 'matematica/b']),
      );
      expect(best['lingua-portuguesa/a']!.correct, 4);
      expect(best['matematica/b']!.correct, 5);
    });

    test('textsReadIn lists the texts read in one subject only', () {
      final attempts = [
        attempt('lingua-portuguesa', 'a', 3),
        attempt('lingua-portuguesa', 'a', 4),
        attempt('lingua-portuguesa', 'b', 1),
        attempt('matematica', 'c', 5),
      ];

      expect(textsReadIn('lingua-portuguesa', attempts), {'a', 'b'});
      expect(textsReadIn('artes', attempts), isEmpty);
    });
  });

  group('weekly goal (BL-09, TC05)', () {
    test('from 1 to 7 texts, 3 by default', () {
      expect(defaultWeeklyGoal, 3);
      expect(isValidWeeklyGoal(0), isFalse);
      expect(isValidWeeklyGoal(1), isTrue);
      expect(isValidWeeklyGoal(7), isTrue);
      expect(isValidWeeklyGoal(8), isFalse);
    });
  });
}
