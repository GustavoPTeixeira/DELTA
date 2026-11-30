import 'package:delta_app/logic/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('readingProgress (BL-08)', () {
    test('goes from 0 at the top to 1 at the end', () {
      expect(readingProgress(0, 1000), 0.0);
      expect(readingProgress(500, 1000), 0.5);
      expect(readingProgress(1000, 1000), 1.0);
    });

    test('stays between 0 and 1 when the scroll bounces past the edges', () {
      expect(readingProgress(1200, 1000), 1.0);
      expect(readingProgress(-50, 1000), 0.0);
    });

    test('a text that fits on the screen counts as read', () {
      expect(readingProgress(0, 0), 1.0);
    });
  });

  group('reachedEndOfText (BL-08)', () {
    test('false while there is text left below', () {
      expect(reachedEndOfText(900, 1000), isFalse);
    });

    test('true at the end, with a small tolerance', () {
      expect(reachedEndOfText(1000, 1000), isTrue);
      expect(reachedEndOfText(980, 1000), isTrue);
    });

    test('true when the text fits on the screen (TC05)', () {
      expect(reachedEndOfText(0, 0), isTrue);
    });
  });

  group('minutesLeft (BL-08)', () {
    test('the remaining share of the reading time, rounded up', () {
      expect(minutesLeft(3, 0), 3);
      expect(minutesLeft(3, 0.5), 2);
    });

    test('never less than 1 minute', () {
      expect(minutesLeft(3, 0.99), 1);
      expect(minutesLeft(3, 1), 1);
    });
  });
}
