import 'package:flutter/material.dart';

import '../logic/gamification.dart';
import '../logic/grading.dart';
import '../logic/quiz_session.dart';
import '../models/attempt_model.dart';
import '../models/text_model.dart';
import '../services/student_services.dart';
import '../widgets/error_view.dart';
import 'result_screen.dart';

/// "Meu progresso" (BL-09): points, texts read, days in a row, the level
/// track and the history of attempts. Everything is calculated from the
/// attempts; nothing extra is stored.
class ProgressScreen extends StatefulWidget {
  final StudentServices services;

  const ProgressScreen({super.key, required this.services});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  // Created once, not on every build (the same lesson as AuthGate).
  late Stream<List<AttemptModel>> _attempts = _watch();

  Stream<List<AttemptModel>> _watch() =>
      widget.services.progress.watchAttempts(widget.services.uid);

  /// Opens a past attempt's result for review, without saving it again.
  Future<void> _openAttempt(AttemptModel attempt) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final questions = await widget.services.content.getQuestions(
        attempt.subjectId,
        attempt.textId,
      );
      if (questions.isEmpty) throw StateError('no questions');
      // BL-20: the questions as drawn, with the alternatives as shown.
      final shown = questionsAsShown(questions, attempt);
      // Only the ids and the title are used in review mode.
      final text = TextModel(
        id: attempt.textId,
        subjectId: attempt.subjectId,
        title: attempt.textTitle,
        body: '',
        author: '',
        source: '',
        readingTimeMin: 0,
        order: 0,
        status: 'published',
      );
      navigator.push(
        MaterialPageRoute(
          builder: (_) => ResultScreen(
            session: QuizSession.review(shown, attempt.answers),
            text: text,
            subjectName: '',
            services: widget.services,
            reviewOnly: true,
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir este resultado.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Meu progresso')),
      body: StreamBuilder<List<AttemptModel>>(
        stream: _attempts,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(
              message: 'Não foi possível carregar seu progresso. Verifique sua conexão.',
              onRetry: () => setState(() => _attempts = _watch()),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final attempts = snapshot.data!;
          final points = totalPoints(attempts);
          final streak = streakDays([
            for (final a in attempts)
              if (a.finishedAt != null) a.finishedAt!,
          ], DateTime.now());

          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              _Summary(
                points: points,
                texts: textsRead(attempts),
                streak: streak,
              ),
              const SizedBox(height: 32),
              _LevelTrack(points: points),
              const SizedBox(height: 32),
              Text('Histórico', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (attempts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('Você ainda não respondeu nenhum questionário.'),
                )
              else
                for (final attempt in attempts)
                  _HistoryTile(
                    attempt: attempt,
                    onTap: () => _openAttempt(attempt),
                  ),
            ],
          );
        },
      ),
    );
  }
}

/// The 3 numbers at the top: points, texts read, days in a row.
class _Summary extends StatelessWidget {
  final int points;
  final int texts;
  final int streak;

  const _Summary({
    required this.points,
    required this.texts,
    required this.streak,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Stat(value: points, label: 'pontos'),
        _Stat(value: texts, label: texts == 1 ? 'texto lido' : 'textos lidos'),
        _Stat(
          value: streak,
          label: streak == 1 ? 'dia seguido' : 'dias seguidos',
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final int value;
  final String label;

  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            '$value',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          Text(label, style: const TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }
}

/// "Nível 2 · Feixe", the 4 levels in order and the way to the next one.
class _LevelTrack extends StatelessWidget {
  final int points;

  const _LevelTrack({required this.points});

  @override
  Widget build(BuildContext context) {
    final level = levelFor(points);
    final next = nextLevelFor(points);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Nível ${level.number} · ${level.name}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final l in levels)
              Chip(
                label: Text(l.name),
                avatar: l.number <= level.number
                    ? const Icon(Icons.check, size: 16)
                    : null,
                backgroundColor: l.number == level.number
                    ? Theme.of(context).colorScheme.primaryContainer
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: progressToNextLevel(points),
          minHeight: 8,
        ),
        const SizedBox(height: 8),
        Text(
          next == null
              ? 'Você chegou ao último nível!'
              : 'Faltam ${pointsToNextLevel(points)} pontos para ${next.name}',
        ),
      ],
    );
  }
}

/// One past attempt: title, then date · score · grade · points.
class _HistoryTile extends StatelessWidget {
  final AttemptModel attempt;
  final VoidCallback onTap;

  const _HistoryTile({required this.attempt, required this.onTap});

  static String _date(DateTime? d) => d == null
      ? 'Enviando…'
      : '${d.day.toString().padLeft(2, '0')}/'
            '${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(attempt.textTitle),
      subtitle: Text(
        '${_date(attempt.finishedAt)} · ${attempt.correct}/${attempt.total} · '
        'Nota ${formatNota(attempt.correct, attempt.total)} · '
        '+${attempt.pointsEarned} pontos',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
