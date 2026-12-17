import 'package:flutter/material.dart';

import '../logic/quiz_session.dart';
import '../models/question_model.dart';
import '../models/text_model.dart';
import '../services/content_repository.dart';
import '../services/reading_store.dart';
import '../widgets/error_view.dart';
import 'result_screen.dart';

/// "Questionário" (BL-08, RF5): the text's questions from Firestore, 5
/// alternatives each, confirmed one at a time with feedback.
class QuizScreen extends StatefulWidget {
  final TextModel text;
  final String subjectName;
  final ContentRepository contentRepository;

  /// Passed on to the result, so "Próximo texto" opens the next reading.
  final ReadingStore readingStore;

  const QuizScreen({
    super.key,
    required this.text,
    required this.subjectName,
    required this.contentRepository,
    required this.readingStore,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  // Loaded once, not on every build (the same lesson as the streams).
  late Future<List<QuestionModel>> _questions = _load();
  QuizSession? _session;

  Future<List<QuestionModel>> _load() => widget.contentRepository.getQuestions(
    widget.text.subjectId,
    widget.text.id,
  );

  void _retry() => setState(() {
    _session = null;
    _questions = _load();
  });

  void _confirm() => setState(() => _session!.confirm());

  void _next() {
    final session = _session!;
    if (!session.isLast) {
      setState(session.next);
      return;
    }
    // Replace the quiz with the result: going back returns to the text.
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ResultScreen(
          session: session,
          text: widget.text,
          subjectName: widget.subjectName,
          contentRepository: widget.contentRepository,
          readingStore: widget.readingStore,
        ),
      ),
    );
  }

  /// Leaving mid-quiz asks first: the answers aren't saved.
  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sair do questionário?'),
        content: const Text('Suas respostas não serão salvas.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Continuar respondendo'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // While answering, the back button asks before leaving.
      canPop: !(_session?.started ?? false),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(widget.subjectName)),
        body: FutureBuilder<List<QuestionModel>>(
          future: _questions,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return ErrorView(
                message: 'Não foi possível carregar as questões. Verifique sua conexão.',
                onRetry: _retry,
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.data!.isEmpty) {
              return const Center(
                child: Text(
                  'Este texto ainda não tem questões.',
                  style: TextStyle(fontSize: 16),
                ),
              );
            }
            final session = _session ??= QuizSession(snapshot.data!);
            // The button lives inside the FutureBuilder: it only redraws its
            // own part of the screen, so a bottomNavigationBar outside it
            // would stay empty until some later setState.
            return Column(
              children: [
                Expanded(
                  child: _QuestionView(
                    session: session,
                    onSelect: (option) =>
                        setState(() => session.select(option)),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: _mainButton(session),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _mainButton(QuizSession session) {
    if (!session.confirmed) {
      return ElevatedButton(
        onPressed: session.canConfirm ? _confirm : null,
        child: const Text('Confirmar resposta'),
      );
    }
    return ElevatedButton(
      onPressed: _next,
      child: Text(session.isLast ? 'Ver resultado' : 'Próxima questão'),
    );
  }
}

/// One question: progress, statement, the 5 alternatives and, after
/// confirming, the feedback.
class _QuestionView extends StatelessWidget {
  final QuizSession session;
  final ValueChanged<int> onSelect;

  const _QuestionView({required this.session, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final question = session.current;
    final total = session.questions.length;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Questão ${session.index + 1} de $total'),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: (session.index + 1) / total),
          const SizedBox(height: 24),
          Text(
            question.statement,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < question.options.length; i++)
            _OptionTile(
              letter: QuizSession.letter(i),
              text: question.options[i],
              selected: session.selected == i,
              // After confirming, the result shows with an icon, not just color.
              result: !session.confirmed
                  ? null
                  : i == question.correctOptionIndex
                  ? _OptionResult.correct
                  : i == session.selected
                  ? _OptionResult.wrong
                  : _OptionResult.other,
              onTap: session.confirmed ? null : () => onSelect(i),
            ),
          if (session.confirmed) _Feedback(session: session),
        ],
      ),
    );
  }
}

enum _OptionResult { correct, wrong, other }

class _OptionTile extends StatelessWidget {
  final String letter;
  final String text;
  final bool selected;
  final _OptionResult? result;
  final VoidCallback? onTap;

  const _OptionTile({
    required this.letter,
    required this.text,
    required this.selected,
    required this.result,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected && result == null ? color : Colors.black12,
          width: selected && result == null ? 2 : 1,
        ),
      ),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: selected ? color : Colors.black12,
          foregroundColor: selected ? Colors.white : Colors.black87,
          child: Text(letter),
        ),
        title: Text(
          text,
          style: TextStyle(
            color: result == _OptionResult.other
                ? Colors.black45
                : Colors.black87,
          ),
        ),
        trailing: switch (result) {
          _OptionResult.correct => const Icon(
            Icons.check_circle,
            color: Colors.green,
            semanticLabel: 'Resposta certa',
          ),
          _OptionResult.wrong => const Icon(
            Icons.cancel,
            color: Colors.red,
            semanticLabel: 'Sua resposta',
          ),
          _ => null,
        },
      ),
    );
  }
}

class _Feedback extends StatelessWidget {
  final QuizSession session;

  const _Feedback({required this.session});

  @override
  Widget build(BuildContext context) {
    final correct = session.lastAnswerCorrect;
    final explanation = session.current.explanation;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: correct ? Colors.green.shade50 : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // A sentence first ("not just color"), then the explanation.
          Text(
            correct
                ? 'Boa! Você acertou.'
                : 'Quase! A resposta certa é a ${session.correctLetter}.',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          if (explanation != null) ...[
            const SizedBox(height: 8),
            Text(explanation),
          ],
        ],
      ),
    );
  }
}
