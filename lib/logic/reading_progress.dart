import 'dart:math';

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
