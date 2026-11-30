import 'package:shared_preferences/shared_preferences.dart';

import '../models/text_model.dart';

/// Reading state saved on the device (BL-08): which texts are unlocked and
/// the chosen text size.
///
/// Everything is saved per student, because a school tablet may be shared:
/// one student's unlocked text must not appear unlocked for the next one.
class ReadingStore {
  final String userId;

  ReadingStore({required this.userId});

  /// 0 small, 1 medium (default), 2 large.
  static const defaultTextSize = 1;

  String _key(String name) => 'reading.$userId.$name';
  String _unlockedKey(TextModel text) =>
      _key('unlocked.${text.subjectId}/${text.id}');

  Future<bool> isUnlocked(TextModel text) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_unlockedKey(text)) ?? false;
  }

  Future<void> markUnlocked(TextModel text) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_unlockedKey(text), true);
  }

  Future<int> textSizeIndex() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getInt(_key('textSize')) ?? defaultTextSize).clamp(0, 2);
  }

  Future<void> setTextSizeIndex(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key('textSize'), index.clamp(0, 2));
  }
}
