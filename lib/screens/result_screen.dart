import 'package:flutter/material.dart';

import '../logic/gamification.dart';
import '../logic/grading.dart';
import '../logic/quiz_session.dart';
import '../models/attempt_model.dart';
import '../models/text_model.dart';
import '../services/student_services.dart';
import 'quiz_screen.dart';
import 'reading_screen.dart';
import 'subject_texts_screen.dart';

/// "Resultado" (BL-08, RF5 output): the grade (nota), the review of each
/// question and what to do next. Saves the attempt as soon as it opens
/// (BL-09), so closing the app doesn't lose the result.
class ResultScreen extends StatefulWidget {
  final QuizSession session;
  final TextModel text;
  final String subjectName;
  final StudentServices services;

  /// A past attempt opened from the Progresso screen (BL-09): it isn't saved
  /// again, and the only action is to go back.
  final bool reviewOnly;

  const ResultScreen({
    super.key,
    required this.session,
    required this.text,
    required this.subjectName,
    required this.services,
    this.reviewOnly = false,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  // Looked up once: the next published text of the same subject, if any.
  late final Future<TextModel?> _nextText = _findNextText();

  bool _saveFailed = false;

  @override
  void initState() {
    super.initState();
    // Once per result screen: "Refazer" opens a new one, so a new attempt.
    if (!widget.reviewOnly) _saveAttempt();
  }

  /// The screen doesn't wait for the server: offline, Firestore keeps the
  /// write in a queue on the device and sends it when the connection returns.
  Future<void> _saveAttempt() async {
    final session = widget.session;
    final attempt = AttemptModel(
      subjectId: widget.text.subjectId,
      textId: widget.text.id,
      textTitle: widget.text.title,
      correct: session.correctCount,
      total: session.questions.length,
      answers: [for (final answer in session.answers) answer ?? -1],
      pointsEarned: pointsFor(session.correctCount),
      // BL-20: which questions were drawn and how the alternatives were shown.
      questionIds: session.questionIds,
      optionOrders: session.encodedOptionOrders,
    );
    try {
      await widget.services.progress.saveAttempt(widget.services.uid, attempt);
      if (mounted && _saveFailed) setState(() => _saveFailed = false);
    } catch (_) {
      if (mounted) setState(() => _saveFailed = true);
    }
  }

  Future<TextModel?> _findNextText() async {
    try {
      final texts = await widget.services.content
          .watchTexts(widget.text.subjectId)
          .first;
      final index = texts.indexWhere((t) => t.id == widget.text.id);
      return index >= 0 && index + 1 < texts.length ? texts[index + 1] : null;
    } catch (_) {
      // Offline or any error: just offer "Voltar aos textos".
      return null;
    }
  }

  /// Back to the subject's text list, however many screens are in between.
  void _backToTexts() {
    Navigator.of(context)
        .popUntil(ModalRoute.withName(SubjectTextsScreen.routeName));
  }

  void _openNextText(TextModel next) {
    final navigator = Navigator.of(context);
    _backToTexts();
    navigator.push(
      MaterialPageRoute(
        builder: (_) => ReadingScreen(
          text: next,
          subjectName: widget.subjectName,
          services: widget.services,
        ),
      ),
    );
  }

  void _retry() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => QuizScreen(
          text: widget.text,
          subjectName: widget.subjectName,
          services: widget.services,
        ),
      ),
    );
  }

  void _showReview(int index) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ReviewSheet(session: widget.session, index: index),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final correct = session.correctCount;
    final total = session.questions.length;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Resultado')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              resultHeadline(correct, total),
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.text.title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 24),
            // The result ring: right answers out of the total.
            Center(
              child: SizedBox(
                width: 120,
                height: 120,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: total == 0 ? 0 : correct / total,
                        strokeWidth: 10,
                        backgroundColor: Colors.black12,
                      ),
                    ),
                    Text(
                      '$correct/$total',
                      style: textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Nota ${formatNota(correct, total)}',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              '+${pointsFor(correct)} pontos',
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (_saveFailed) ...[
              const SizedBox(height: 16),
              _SaveFailedBanner(onRetry: _saveAttempt),
            ],
            const SizedBox(height: 32),
            Text('Revisão', style: textTheme.titleMedium),
            const SizedBox(height: 8),
            for (var i = 0; i < total; i++)
              _ReviewRow(
                number: i + 1,
                statement: session.questions[i].statement,
                correct: session.isCorrectAt(i),
                onReview: session.isCorrectAt(i) ? null : () => _showReview(i),
              ),
            const SizedBox(height: 24),
            if (widget.reviewOnly)
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Voltar'),
              )
            else ...[
              FutureBuilder<TextModel?>(
                future: _nextText,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const ElevatedButton(
                      onPressed: null,
                      child: Text('Carregando…'),
                    );
                  }
                  final next = snapshot.data;
                  return ElevatedButton(
                    onPressed: next == null
                        ? _backToTexts
                        : () => _openNextText(next),
                    child: Text(
                      next == null ? 'Voltar aos textos' : 'Próximo texto',
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: _retry, child: const Text('Refazer')),
              TextButton(
                // Back to the first screen of the app: Matérias.
                onPressed: () =>
                    Navigator.of(context).popUntil((route) => route.isFirst),
                child: const Text('Voltar às matérias'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shown when the attempt couldn't be saved (e.g. the server refused it).
/// The result stays on screen; the student can try again.
class _SaveFailedBanner extends StatelessWidget {
  final VoidCallback onRetry;

  const _SaveFailedBanner({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off, color: Colors.orange),
          const SizedBox(width: 8),
          const Expanded(child: Text('Não foi possível salvar seu resultado.')),
          TextButton(onPressed: onRetry, child: const Text('Tentar novamente')),
        ],
      ),
    );
  }
}

/// One line of the review: ✓ or ✕, the start of the statement and, for a
/// wrong answer, "Rever ›".
class _ReviewRow extends StatelessWidget {
  final int number;
  final String statement;
  final bool correct;
  final VoidCallback? onReview;

  const _ReviewRow({
    required this.number,
    required this.statement,
    required this.correct,
    required this.onReview,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: correct
          ? const Icon(
              Icons.check_circle,
              color: Colors.green,
              semanticLabel: 'Acertou',
            )
          : const Icon(Icons.cancel, color: Colors.red, semanticLabel: 'Errou'),
      title: Text(
        '$number. $statement',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: onReview == null
          ? null
          : TextButton(onPressed: onReview, child: const Text('Rever ›')),
    );
  }
}

/// "Rever": the question again, with the student's answer, the right one
/// and the explanation (TC18).
class _ReviewSheet extends StatelessWidget {
  final QuizSession session;
  final int index;

  const _ReviewSheet({required this.session, required this.index});

  @override
  Widget build(BuildContext context) {
    final question = session.questions[index];
    final answer = session.answers[index];
    final right = question.correctOptionIndex;
    String option(int i) => '${QuizSession.letter(i)}) ${question.options[i]}';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Questão ${index + 1}',
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 8),
            Text(
              question.statement,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            _AnswerLine(
              icon: const Icon(Icons.cancel, color: Colors.red),
              text: answer == null
                  ? 'Sua resposta: sem resposta'
                  : 'Sua resposta: ${option(answer)}',
            ),
            const SizedBox(height: 8),
            _AnswerLine(
              icon: const Icon(Icons.check_circle, color: Colors.green),
              text: 'Resposta certa: ${option(right)}',
            ),
            if (question.explanation != null) ...[
              const SizedBox(height: 16),
              Text(question.explanation!),
            ],
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Fechar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerLine extends StatelessWidget {
  final Icon icon;
  final String text;

  const _AnswerLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        icon,
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    );
  }
}
