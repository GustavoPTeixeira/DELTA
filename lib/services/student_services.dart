import '../logic/quiz_session.dart';
import '../models/question_model.dart';
import 'content_repository.dart';
import 'progress_repository.dart';
import 'reading_store.dart';

/// Starts a quiz from a text's question bank (BL-20).
typedef QuizStarter = QuizSession Function(List<QuestionModel> bank);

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

  /// How a quiz starts (BL-20): in the app, 5 questions drawn at random with
  /// the alternatives shuffled. Tests can pass a draw with a fixed seed.
  final QuizStarter newQuiz;

  const StudentServices({
    required this.uid,
    required this.content,
    required this.progress,
    required this.reading,
    this.newQuiz = QuizSession.draw,
  });

  /// The real services, on Firebase, for the signed-in student.
  factory StudentServices.forUser(String uid) => StudentServices(
    uid: uid,
    content: ContentRepository(),
    progress: ProgressRepository(),
    reading: ReadingStore(userId: uid),
  );
}
