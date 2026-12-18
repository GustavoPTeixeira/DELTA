import 'package:delta_app/logic/reading_progress.dart';
import 'package:delta_app/models/attempt_model.dart';
import 'package:delta_app/models/reading_position_model.dart';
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

  // BL-09 (9e): two texts the student started, newest first.
  const geometria = ReadingPositionModel(
    subjectId: 'matematica',
    textId: 'geometria',
    textTitle: 'Geometria',
    progress: 0.6,
  );
  const novaLingua = ReadingPositionModel(
    subjectId: 'lingua-portuguesa',
    textId: 'nova-lingua-brasileira',
    textTitle: 'Nova língua brasileira',
    progress: 0.38,
  );

  AttemptModel quizOn(ReadingPositionModel text, {int correct = 4}) =>
      AttemptModel(
        subjectId: text.subjectId,
        textId: text.textId,
        textTitle: text.textTitle,
        correct: correct,
        total: 5,
        answers: const [0, 0, 0, 0, 0],
        pointsEarned: correct * 10,
      );

  group('textInProgress (BL-09, 9e)', () {
    test('the most recent text without a quiz', () {
      expect(textInProgress([geometria, novaLingua], [])?.textId, 'geometria');
      expect(
        textInProgress([geometria, novaLingua], [quizOn(geometria)])?.textId,
        'nova-lingua-brasileira',
      );
    });

    test('TC13: nothing in progress when every text read was answered', () {
      expect(textInProgress([], []), isNull);
      expect(textInProgress([novaLingua], [quizOn(novaLingua)]), isNull);
    });
  });

  group('textChipLabel (BL-09)', () {
    test('"Novo" for a text never opened', () {
      expect(textChipLabel(), 'Novo');
    });

    test('"Lendo · 38%" while the student is reading it', () {
      expect(textChipLabel(reading: novaLingua), 'Lendo · 38%');
    });

    test('the best score wins over the reading position', () {
      expect(
        textChipLabel(best: quizOn(novaLingua), reading: novaLingua),
        '✓ 4/5',
      );
    });
  });

  group('shouldSaveReadingPosition (BL-09, 9e)', () {
    test('saves when the student moved', () {
      expect(shouldSaveReadingPosition(0.5, 0), isTrue);
      expect(shouldSaveReadingPosition(0.2, 0.5), isTrue); // went back up
      expect(shouldSaveReadingPosition(1, 0), isTrue); // fits on the screen
    });

    test('saves nothing for a text opened and closed', () {
      expect(shouldSaveReadingPosition(0, 0), isFalse);
      expect(shouldSaveReadingPosition(0.385, 0.38), isFalse);
    });
  });
}
