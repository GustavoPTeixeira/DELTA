// Result rules (BL-08, RF5 output: the student sees their grade).
// Pure functions, with no screen, so they're easy to unit test.

/// The grade (nota) from 0 to 10 with a decimal comma, as Brazilian schools
/// write it: 4 of 5 → "8,0"; 2 of 3 → "6,7".
String formatNota(int correct, int total) {
  if (total <= 0) return '0,0';
  return (correct * 10 / total).toStringAsFixed(1).replaceAll('.', ',');
}

/// The headline of the result screen, by the share of right answers.
String resultHeadline(int correct, int total) {
  final share = total <= 0 ? 0.0 : correct / total;
  if (share >= 0.8) return 'Mandou bem';
  if (share >= 0.6) return 'Bom trabalho';
  return 'Vale revisar o texto';
}
