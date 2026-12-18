import 'package:flutter/material.dart';

import '../logic/gamification.dart';
import '../logic/reading_progress.dart';
import '../models/attempt_model.dart';
import '../models/reading_position_model.dart';
import '../models/subject_model.dart';
import '../models/text_model.dart';
import '../services/auth_service.dart';
import '../services/student_services.dart';
import '../widgets/error_view.dart';
import 'profile_screen.dart';
import 'progress_screen.dart';
import 'reading_screen.dart';
import 'subject_texts_screen.dart';

/// "Matérias": the subjects come from Firestore (BL-08).
class SubjectsScreen extends StatefulWidget {
  /// The signed-in student's services (content, progress, reading state).
  final StudentServices services;

  const SubjectsScreen({super.key, required this.services});

  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends State<SubjectsScreen> {
  // Created once, not on every build (the same lesson as AuthGate).
  late Stream<List<SubjectModel>> _subjects = widget.services.content
      .watchSubjects();

  // BL-09 (9d): the student's history and weekly goal, for the points card
  // and "N de M lidos".
  late final Stream<List<AttemptModel>> _attempts = widget.services.progress
      .watchAttempts(widget.services.uid);
  late final Stream<int> _goal = widget.services.progress.watchWeeklyGoal(
    widget.services.uid,
  );

  // BL-09 (9e): where the student stopped reading, for "Continue lendo".
  late final Stream<List<ReadingPositionModel>> _reading = widget
      .services
      .progress
      .watchReading(widget.services.uid);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Matérias', style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Colors.black),
        actions: [
          // BL-09: until BL-07 adds the bottom bar, Progresso opens from here.
          IconButton(
            icon: const Icon(Icons.emoji_events_outlined),
            tooltip: 'Meu progresso',
            onPressed: _openProgress,
          ),
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Meu Perfil',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ProfileScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sair da conta',
            onPressed: () async {
              // Sign out from Firebase Auth.
              // StreamBuilder in main.dart automatically reverts to LoginScreen.
              await AuthService().logout();
            },
          ),
        ],
      ),
      body: StreamBuilder<List<SubjectModel>>(
        stream: _subjects,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(
              message: 'Não foi possível carregar as matérias. Verifique sua conexão.',
              // A new stream retries: the same trick as AuthGate.
              onRetry: () => setState(
                () => _subjects = widget.services.content.watchSubjects(),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final subjects = snapshot.data!;
          return StreamBuilder<List<AttemptModel>>(
            stream: _attempts,
            builder: (context, attemptsSnapshot) {
              // Without the history (loading or an error) the subjects still
              // work; the card and the counts just start from zero.
              final attempts = attemptsSnapshot.data ?? const <AttemptModel>[];
              return StreamBuilder<List<ReadingPositionModel>>(
                stream: _reading,
                builder: (context, readingSnapshot) {
                  // The last text in progress, if its subject is listed.
                  final inProgress = textInProgress(
                    readingSnapshot.data ?? const <ReadingPositionModel>[],
                    attempts,
                  );
                  final subjectOfText = {
                    for (final subject in subjects) subject.id: subject,
                  }[inProgress?.subjectId];
                  return ListView(
                    children: [
                      if (inProgress != null && subjectOfText != null)
                        _ContinueReadingCard(
                          position: inProgress,
                          subjectName: subjectOfText.name,
                          onTap: () =>
                              _continueReading(subjectOfText, inProgress),
                        ),
                      _PointsCard(
                        attempts: attempts,
                        goal: _goal,
                        onChangeGoal: _changeGoal,
                        onOpenProgress: _openProgress,
                      ),
                      for (final subject in subjects) ...[
                        _SubjectTile(
                          subject: subject,
                          services: widget.services,
                          readTextIds: textsReadIn(subject.id, attempts),
                          onTap: () => _openSubject(subject),
                        ),
                        const Divider(height: 1),
                      ],
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  void _openSubject(SubjectModel subject) {
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: SubjectTextsScreen.routeName),
        builder: (_) =>
            SubjectTextsScreen(subject: subject, services: widget.services),
      ),
    );
  }

  /// "Continue lendo" (BL-09, 9e): the subject's texts and, on top, the text
  /// at the saved position. The texts stay underneath so "Voltar aos textos"
  /// on the result still finds them.
  Future<void> _continueReading(
    SubjectModel subject,
    ReadingPositionModel position,
  ) async {
    TextModel? text;
    try {
      text = await widget.services.content.getText(
        position.subjectId,
        position.textId,
      );
    } catch (_) {
      // Offline, or the text was unpublished (the rules refuse it).
    }
    if (!mounted) return;
    if (text == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o texto.')),
      );
      return;
    }
    final opened = text;
    _openSubject(subject);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReadingScreen(
          text: opened,
          subjectName: subject.name,
          services: widget.services,
          startAt: position.progress,
        ),
      ),
    );
  }

  void _openProgress() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProgressScreen(services: widget.services),
      ),
    );
  }

  /// "Alterar": the student picks their own goal, from 1 to 7 texts.
  Future<void> _changeGoal(int current) async {
    final chosen = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Quantos textos por semana?'),
        contentPadding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var goal = minWeeklyGoal; goal <= maxWeeklyGoal; goal++)
                ChoiceChip(
                  label: Text('$goal'),
                  selected: goal == current,
                  onSelected: (_) => Navigator.pop(context, goal),
                ),
            ],
          ),
        ],
      ),
    );
    if (chosen == null || chosen == current || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.services.progress.setWeeklyGoal(widget.services.uid, chosen);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Não foi possível salvar a meta.')),
      );
    }
  }
}

/// "Continue lendo" (BL-09, 9e): the last text in progress, at the top of
/// Matérias. It's only built when there is one (TC13).
class _ContinueReadingCard extends StatelessWidget {
  final ReadingPositionModel position;
  final String subjectName;
  final VoidCallback onTap;

  const _ContinueReadingCard({
    required this.position,
    required this.subjectName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: ListTile(
        leading: const Icon(Icons.menu_book_outlined),
        title: const Text('Continue lendo'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${position.textTitle} · $subjectName'),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: position.progress),
          ],
        ),
        trailing: Text('${(position.progress * 100).round()}%'),
        onTap: onTap,
      ),
    );
  }
}

/// Top of Matérias (BL-09, 9d): points, level, the way to the next level and
/// the weekly goal. Tapping it opens Meu progresso.
class _PointsCard extends StatelessWidget {
  final List<AttemptModel> attempts;
  final Stream<int> goal;
  final ValueChanged<int> onChangeGoal;
  final VoidCallback onOpenProgress;

  const _PointsCard({
    required this.attempts,
    required this.goal,
    required this.onChangeGoal,
    required this.onOpenProgress,
  });

  @override
  Widget build(BuildContext context) {
    final points = totalPoints(attempts);
    final level = levelFor(points);
    final next = nextLevelFor(points);
    final primary = Theme.of(context).colorScheme.primary;

    return Card(
      margin: const EdgeInsets.all(16),
      child: InkWell(
        onTap: onOpenProgress,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '$points pontos',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const Text('  ·  '),
                  Text('Nível ${level.number} · ${level.name}'),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: progressToNextLevel(points)),
              const SizedBox(height: 4),
              Text(
                next == null
                    ? 'Você chegou ao último nível!'
                    : 'Faltam ${pointsToNextLevel(points)} pontos para ${next.name}',
                style: const TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 8),
              StreamBuilder<int>(
                stream: goal,
                builder: (context, snapshot) {
                  final weeklyGoal = snapshot.data ?? defaultWeeklyGoal;
                  final done = textsThisWeek(attempts, DateTime.now());
                  return Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Meta da semana: $done de $weeklyGoal textos',
                        ),
                      ),
                      // One dot per text of the goal, filled as they're read.
                      for (var i = 0; i < weeklyGoal; i++)
                        Padding(
                          padding: const EdgeInsets.only(left: 2),
                          child: Icon(
                            Icons.circle,
                            size: 10,
                            color: i < done ? primary : Colors.black26,
                          ),
                        ),
                      TextButton(
                        onPressed: () => onChangeGoal(weeklyGoal),
                        child: const Text('Alterar'),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One subject with "N de M lidos" and a progress bar (TC14). It listens to
/// its own published texts to know M.
class _SubjectTile extends StatefulWidget {
  final SubjectModel subject;
  final StudentServices services;
  final Set<String> readTextIds;
  final VoidCallback onTap;

  const _SubjectTile({
    required this.subject,
    required this.services,
    required this.readTextIds,
    required this.onTap,
  });

  @override
  State<_SubjectTile> createState() => _SubjectTileState();
}

class _SubjectTileState extends State<_SubjectTile> {
  // Created once, not on every build (the same lesson as AuthGate).
  late final Stream<List<TextModel>> _texts = widget.services.content
      .watchTexts(widget.subject.id);

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(widget.subject.name, style: const TextStyle(fontSize: 16)),
      subtitle: StreamBuilder<List<TextModel>>(
        stream: _texts,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const SizedBox.shrink();
          final texts = snapshot.data!;
          if (texts.isEmpty) return const Text('Nenhum texto ainda');
          // Only texts that are still published count.
          final read = texts
              .where((t) => widget.readTextIds.contains(t.id))
              .length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$read de ${texts.length} ${texts.length == 1 ? 'lido' : 'lidos'}',
              ),
              const SizedBox(height: 4),
              LinearProgressIndicator(value: read / texts.length),
            ],
          );
        },
      ),
      trailing: const Icon(
        Icons.arrow_forward_ios,
        size: 16,
        color: Colors.grey,
      ),
      onTap: widget.onTap,
    );
  }
}
