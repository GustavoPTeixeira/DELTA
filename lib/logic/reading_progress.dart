import 'dart:math';

import '../models/attempt_model.dart';
import '../models/reading_position_model.dart';

// Reading rules (BL-08, RF5 pre-condition: the quiz unlocks after reading).
// Pure functions, with no screen or Firebase, so they're easy to unit test.

/// 0.0 at the top, 1.0 at the end. A text that fits on the screen counts as read.
///
/// [maxScrollExtent] is how far the text can scroll; 0 means it all fits.
double readingProgress(double offset, double maxScrollExtent) {
  if (maxScrollExtent <= 0) return 1.0;
  return (offset / maxScrollExtent).clamp(0.0, 1.0);
}

/// Reached the end, with a small tolerance (in pixels) for the scroll bounce
/// and rounding.
bool reachedEndOfText(
  double offset,
  double maxScrollExtent, {
  double tolerance = 24,
}) {
  return maxScrollExtent <= 0 || offset >= maxScrollExtent - tolerance;
}

/// "cerca de N min restantes": the remaining share of the reading time,
/// rounded up and never less than 1.
int minutesLeft(int readingTimeMin, double progress) {
  return max(1, (readingTimeMin * (1 - progress)).ceil());
}

/// "Continue lendo" (BL-09, 9e): the most recent position whose text has no
/// quiz yet. [positions] come newest first, as watchReading lists them.
/// Null when nothing is in progress, and then the card disappears (TC13).
ReadingPositionModel? textInProgress(
  List<ReadingPositionModel> positions,
  Iterable<AttemptModel> attempts,
) {
  final answered = {for (final attempt in attempts) attempt.textKey};
  for (final position in positions) {
    if (!answered.contains(position.textKey)) return position;
  }
  return null;
}

/// The chip on each text (BL-09): the best score, "Lendo · 38%" or "Novo".
String textChipLabel({AttemptModel? best, ReadingPositionModel? reading}) {
  if (best != null) return '✓ ${best.correct}/${best.total}';
  if (reading != null) return 'Lendo · ${(reading.progress * 100).round()}%';
  return 'Novo';
}

/// Whether leaving the reading screen saves the position (BL-09, 9e): only
/// if the student moved at least 1% from where the text opened, so opening
/// and closing a text writes nothing.
bool shouldSaveReadingPosition(double progress, double openedAt) =>
    progress > 0 && (progress - openedAt).abs() >= 0.01;
