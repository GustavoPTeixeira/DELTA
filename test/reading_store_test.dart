import 'package:delta_app/models/text_model.dart';
import 'package:delta_app/services/reading_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const text = TextModel(
    id: 'nova-lingua-brasileira',
    subjectId: 'lingua-portuguesa',
    title: 'Nova língua brasileira',
    body: 'Texto.',
    author: 'Valentina Leite',
    source: 'Ciência Hoje das Crianças',
    readingTimeMin: 3,
    order: 1,
    status: 'published',
  );

  // An in-memory version of the device storage: nothing real is touched.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('ReadingStore (BL-08)', () {
    test('a text starts locked and stays unlocked once marked', () async {
      final ana = ReadingStore(userId: 'ana');

      expect(await ana.isUnlocked(text), isFalse);
      await ana.markUnlocked(text);
      expect(await ana.isUnlocked(text), isTrue);
    });

    test('one student unlocking a text does not unlock it for another (shared tablet)', () async {
      await ReadingStore(userId: 'ana').markUnlocked(text);

      expect(await ReadingStore(userId: 'bia').isUnlocked(text), isFalse);
    });

    test('text size starts at medium and is remembered per student', () async {
      final ana = ReadingStore(userId: 'ana');
      expect(await ana.textSizeIndex(), 1);

      await ana.setTextSizeIndex(2);
      expect(await ana.textSizeIndex(), 2);
      expect(await ReadingStore(userId: 'bia').textSizeIndex(), 1);
    });
  });
}
