import 'package:flutter/material.dart';

import '../logic/gamification.dart';
import '../logic/reading_progress.dart';
import '../models/attempt_model.dart';
import '../models/reading_position_model.dart';
import '../models/subject_model.dart';
import '../models/text_model.dart';
import '../services/student_services.dart';
import '../widgets/error_view.dart';
import 'reading_screen.dart';

/// "Textos da matéria": the published texts of one subject (BL-08).
class SubjectTextsScreen extends StatefulWidget {
  /// The route's name, so the result screen can go back to it with popUntil
  /// without knowing how many screens are in between.
  static const routeName = '/textos';

  final SubjectModel subject;
  final StudentServices services;

  const SubjectTextsScreen({
    super.key,
    required this.subject,
    required this.services,
  });

  @override
  State<SubjectTextsScreen> createState() => _SubjectTextsScreenState();
}

class _SubjectTextsScreenState extends State<SubjectTextsScreen> {
  // Created once, not on every build (the same lesson as AuthGate).
  late Stream<List<TextModel>> _texts = _watch();

  Stream<List<TextModel>> _watch() =>
      widget.services.content.watchTexts(widget.subject.id);

  // BL-09 (9d): the student's history, for the "✓ 4/5" / "Novo" chips.
  late final Stream<List<AttemptModel>> _attempts = widget.services.progress
      .watchAttempts(widget.services.uid);

  // BL-09 (9e): where the student stopped in each text, for "Lendo · 38%"
  // and to reopen a text in progress at that point.
  late final Stream<List<ReadingPositionModel>> _reading = widget
      .services
      .progress
      .watchReading(widget.services.uid);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.subject.name)),
      body: StreamBuilder<List<TextModel>>(
        stream: _texts,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(
              message:
                  'Não foi possível carregar os textos. Verifique sua conexão.',
              onRetry: () => setState(() => _texts = _watch()),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final texts = snapshot.data!;
          if (texts.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Nenhum texto cadastrado nesta matéria ainda.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
              ),
            );
          }

          return StreamBuilder<List<AttemptModel>>(
            stream: _attempts,
            builder: (context, attemptsSnapshot) {
              return StreamBuilder<List<ReadingPositionModel>>(
                stream: _reading,
                builder: (context, readingSnapshot) {
                  // Without the history or the positions (loading or an
                  // error) the list still works, with "Novo" chips.
                  final best = bestAttemptByText(
                    attemptsSnapshot.data ?? const <AttemptModel>[],
                  );
                  final reading = {
                    for (final position
                        in readingSnapshot.data ??
                            const <ReadingPositionModel>[])
                      position.textKey: position,
                  };
                  return ListView.separated(
                    itemCount: texts.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final text = texts[index];
                      final key = '${text.subjectId}/${text.id}';
                      final attempt = best[key];
                      // Only a text in progress reopens where the student
                      // stopped; an answered one opens at the top.
                      final position = attempt == null ? reading[key] : null;
                      return ListTile(
                        title: Text(text.title),
                        // The TCC methodology: every text credits its author and source.
                        subtitle: Text(
                          '${text.credit}\n${text.readingTimeMin} min de leitura',
                        ),
                        isThreeLine: true,
                        // "✓ 4/5", "Lendo · 38%" or "Novo" (BL-09).
                        trailing: Chip(
                          label: Text(
                            textChipLabel(best: attempt, reading: position),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ReadingScreen(
                                text: text,
                                subjectName: widget.subject.name,
                                services: widget.services,
                                startAt: position?.progress ?? 0,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
