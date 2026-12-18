import 'package:cloud_firestore/cloud_firestore.dart';

import '../logic/gamification.dart';
import '../models/attempt_model.dart';

/// The student's progress (BL-09): quiz attempts and the weekly goal.
/// In 9d it also keeps the reading position ("Continue lendo").
///
/// Like the other repositories, Firestore is passed in so tests can use a fake.
class ProgressRepository {
  final FirebaseFirestore _firestore;

  ProgressRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _attempts(String uid) =>
      _firestore.collection('users').doc(uid).collection('attempts');

  /// Saves a finished quiz. finishedAt is the server's time: the rules refuse
  /// a date sent by the phone, so nobody fakes their streak.
  Future<void> saveAttempt(String uid, AttemptModel attempt) {
    return _attempts(uid)
        .add({...attempt.toMap(), 'finishedAt': FieldValue.serverTimestamp()});
  }

  /// The student's history, newest first.
  Stream<List<AttemptModel>> watchAttempts(String uid) {
    return _attempts(uid)
        .orderBy('finishedAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => AttemptModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  /// The student's weekly goal, live: 3 texts until they choose one.
  Stream<int> watchWeeklyGoal(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .snapshots()
        .map(
          (doc) =>
              (doc.data()?['weeklyGoal'] as num?)?.toInt() ?? defaultWeeklyGoal,
        );
  }

  /// The student's own weekly goal, from 1 to 7 texts.
  Future<void> setWeeklyGoal(String uid, int goal) {
    if (!isValidWeeklyGoal(goal)) {
      throw ArgumentError.value(
        goal,
        'goal',
        'must be from $minWeeklyGoal to $maxWeeklyGoal',
      );
    }
    return _firestore.collection('users').doc(uid).update({'weeklyGoal': goal});
  }
}
