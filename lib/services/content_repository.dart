import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/question_model.dart';
import '../models/subject_model.dart';
import '../models/text_model.dart';

/// Reads the reading content (BL-08): subjects → texts → questions.
///
/// Like AuthService, Firestore is passed in so tests can use a fake.
class ContentRepository {
  final FirebaseFirestore _firestore;

  ContentRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _texts(String subjectId) =>
      _firestore.collection('subjects').doc(subjectId).collection('texts');

  Stream<List<SubjectModel>> watchSubjects() {
    return _firestore
        .collection('subjects')
        .orderBy('order')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => SubjectModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  /// Only published texts: the rules refuse a student query without this filter.
  ///
  /// Sorted here instead of with orderBy('order'): combining a where on one
  /// field with an orderBy on another would need a composite index in
  /// Firestore, and each subject has only a few texts.
  Stream<List<TextModel>> watchTexts(String subjectId) {
    return _texts(subjectId)
        .where('status', isEqualTo: 'published')
        .snapshots()
        .map((snapshot) {
          final texts = snapshot.docs
              .map((doc) => TextModel.fromMap(doc.data(), doc.id, subjectId))
              .toList();
          texts.sort((a, b) => a.order.compareTo(b.order));
          return texts;
        });
  }

  Future<TextModel?> getText(String subjectId, String textId) async {
    final doc = await _texts(subjectId).doc(textId).get();
    final data = doc.data();
    if (!doc.exists || data == null) return null;
    return TextModel.fromMap(data, doc.id, subjectId);
  }

  Future<List<QuestionModel>> getQuestions(
    String subjectId,
    String textId,
  ) async {
    final snapshot = await _texts(subjectId)
        .doc(textId)
        .collection('questions')
        .orderBy('order')
        .get();
    return snapshot.docs
        .map((doc) => QuestionModel.fromMap(doc.data(), doc.id))
        .toList();
  }
}
