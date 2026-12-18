import 'package:delta_app/services/content_repository.dart';
import 'package:delta_app/services/progress_repository.dart';
import 'package:delta_app/services/reading_store.dart';
import 'package:delta_app/services/student_services.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

/// Everything a student's screens need, on one fake Firestore.
/// Pass [content] to use a special repository (e.g. one that fails first).
StudentServices fakeStudentServices(
  FakeFirebaseFirestore firestore, {
  String uid = 'ana',
  ContentRepository? content,
  ProgressRepository? progress,
}) {
  return StudentServices(
    uid: uid,
    content: content ?? ContentRepository(firestore: firestore),
    progress: progress ?? ProgressRepository(firestore: firestore),
    reading: ReadingStore(userId: uid),
  );
}
