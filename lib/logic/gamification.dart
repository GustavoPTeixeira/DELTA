import '../models/attempt_model.dart';

// Gamification rules (BL-09, TCC section 2.3: points, levels and goals set by
// the student). Pure functions, with no screen or Firebase.
//
// ⚠️ The values below still need to be validated with the advisor before the
// pilot. They live only here, so changing them means changing these lines.

const pointsPerCorrectAnswer = 10;

/// One step of the "path of light".
class Level {
  final int number;
  final String name;
  final int minPoints;

  const Level(this.number, this.name, this.minPoints);
}

const levels = [
  Level(1, 'Faísca', 0),
  Level(2, 'Feixe', 200),
  Level(3, 'Prisma', 550),
  Level(4, 'Espectro', 1000),
];

const defaultWeeklyGoal = 3;
const minWeeklyGoal = 1;
const maxWeeklyGoal = 7;

int pointsFor(int correct) => correct * pointsPerCorrectAnswer;

/// The student's points: the sum of every attempt. Calculated from the
/// attempts instead of stored, so it can never drift from the history.
int totalPoints(Iterable<AttemptModel> attempts) =>
    attempts.fold(0, (sum, attempt) => sum + attempt.pointsEarned);

/// Different texts with at least one finished quiz.
int textsRead(Iterable<AttemptModel> attempts) =>
    attempts.map((a) => a.textKey).toSet().length;

/// The best attempt of each text, keyed by "subjectId/textId" (BL-09, 9d):
/// the "✓ 4/5" chip on the text list.
Map<String, AttemptModel> bestAttemptByText(Iterable<AttemptModel> attempts) {
  final best = <String, AttemptModel>{};
  for (final attempt in attempts) {
    final current = best[attempt.textKey];
    if (current == null || attempt.correct > current.correct) {
      best[attempt.textKey] = attempt;
    }
  }
  return best;
}

/// Ids of the texts with at least one finished quiz in one subject:
/// the "N" of "N de M lidos".
Set<String> textsReadIn(String subjectId, Iterable<AttemptModel> attempts) => {
  for (final attempt in attempts)
    if (attempt.subjectId == subjectId) attempt.textId,
};

Level levelFor(int points) =>
    levels.lastWhere((l) => points >= l.minPoints, orElse: () => levels.first);

/// The next level, or null at the last one.
Level? nextLevelFor(int points) {
  for (final level in levels) {
    if (level.minPoints > points) return level;
  }
  return null;
}

/// "Faltam N pontos para …" (0 at the last level).
int pointsToNextLevel(int points) {
  final next = nextLevelFor(points);
  return next == null ? 0 : next.minPoints - points;
}

/// How far the student is between their level and the next one (0.0–1.0).
double progressToNextLevel(int points) {
  final current = levelFor(points);
  final next = nextLevelFor(points);
  if (next == null) return 1.0;
  return (points - current.minPoints) / (next.minPoints - current.minPoints);
}

DateTime _day(DateTime time) => DateTime(time.year, time.month, time.day);

/// Days in a row with at least one finished quiz. If nothing was done today
/// yet, the streak is still alive from yesterday; it only breaks when a
/// whole day goes by without an attempt.
int streakDays(Iterable<DateTime> finishedAt, DateTime now) {
  final days = finishedAt.map(_day).toSet();
  var day = _day(now);
  if (!days.contains(day)) day = DateTime(day.year, day.month, day.day - 1);
  var streak = 0;
  while (days.contains(day)) {
    streak++;
    // Built from the date parts, so daylight-saving changes don't skip a day.
    day = DateTime(day.year, day.month, day.day - 1);
  }
  return streak;
}

/// Monday 00:00 of the current week (the week starts on Monday).
DateTime startOfWeek(DateTime now) {
  final today = _day(now);
  return DateTime(today.year, today.month, today.day - (today.weekday - 1));
}

/// Different texts with a finished quiz since Monday, for the weekly goal.
int textsThisWeek(Iterable<AttemptModel> attempts, DateTime now) {
  final monday = startOfWeek(now);
  return attempts
      .where((a) => a.finishedAt != null && !a.finishedAt!.isBefore(monday))
      .map((a) => a.textKey)
      .toSet()
      .length;
}

bool isValidWeeklyGoal(int goal) =>
    goal >= minWeeklyGoal && goal <= maxWeeklyGoal;
