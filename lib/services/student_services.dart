import 'content_repository.dart';
import 'progress_repository.dart';
import 'reading_store.dart';

/// Everything a student's screens need, created once by AuthGate and passed
/// from screen to screen as a single object (BL-09).
///
/// It's the idea that Riverpod (BL-06) automates: the screens ask for one
/// bundle of services instead of 3 or 4 separate parameters each.
class StudentServices {
  /// The signed-in student's uid.
  final String uid;

  final ContentRepository content;
  final ProgressRepository progress;
  final ReadingStore reading;

  const StudentServices({
    required this.uid,
    required this.content,
    required this.progress,
    required this.reading,
  });

  /// The real services, on Firebase, for the signed-in student.
  factory StudentServices.forUser(String uid) => StudentServices(
    uid: uid,
    content: ContentRepository(),
    progress: ProgressRepository(),
    reading: ReadingStore(userId: uid),
  );
}
