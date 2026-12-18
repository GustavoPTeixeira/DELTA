import 'package:flutter/material.dart';

import '../logic/reading_progress.dart';
import '../models/text_model.dart';
import '../services/student_services.dart';
import '../services/reading_store.dart';
import 'quiz_screen.dart';

/// "Leitura" (BL-08, RF4): the text from Firestore. The quiz unlocks only
/// after reading to the end (RF5 pre-condition).
class ReadingScreen extends StatefulWidget {
  final TextModel text;
  final String subjectName;
  final StudentServices services;

  /// Where the student stopped last time, from 0.0 to 1.0 (BL-09, 9e).
  /// 0 opens at the top.
  final double startAt;

  const ReadingScreen({
    super.key,
    required this.text,
    required this.subjectName,
    required this.services,
    this.startAt = 0,
  });

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  static const _textSizes = [16.0, 18.0, 21.0];
  static const _textSizeNames = ['Pequeno', 'Médio', 'Grande'];

  final _scroll = ScrollController();
  double _progress = 0;
  bool _unlocked = false;
  int _textSize = ReadingStore.defaultTextSize;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_updateProgress);
    _loadSaved();
    // After the first frame we know whether the text fits on the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateProgress());
  }

  @override
  void dispose() {
    _savePosition();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final unlocked = await widget.services.reading.isUnlocked(widget.text);
    final textSize = await widget.services.reading.textSizeIndex();
    if (!mounted) return;
    setState(() {
      _unlocked = _unlocked || unlocked;
      _textSize = textSize;
    });
    // A different text size changes the text's height: measure again, then
    // go back to where the student stopped (BL-09, 9e).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _restorePosition();
      _updateProgress();
    });
  }

  // The saved share of the text, applied to how far it scrolls now: the
  // same point on any screen and text size.
  void _restorePosition() {
    if (!mounted || !_scroll.hasClients || widget.startAt <= 0) return;
    _scroll.jumpTo(widget.startAt * _scroll.position.maxScrollExtent);
  }

  // Saved when leaving the screen (BL-09, 9e). Without awaiting: Firestore
  // keeps the write (even offline), and leaving never waits for the network.
  void _savePosition() {
    if (!shouldSaveReadingPosition(_progress, widget.startAt)) return;
    widget.services.progress
        .saveReadingPosition(widget.services.uid, widget.text, _progress)
        .ignore();
  }

  void _updateProgress() {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    final reached = reachedEndOfText(position.pixels, position.maxScrollExtent);
    // Once unlocked, it stays unlocked (TC06).
    if (reached && !_unlocked) {
      widget.services.reading.markUnlocked(widget.text);
    }
    setState(() {
      _progress = readingProgress(position.pixels, position.maxScrollExtent);
      _unlocked = _unlocked || reached;
    });
  }

  void _setTextSize(int index) {
    setState(() => _textSize = index);
    widget.services.reading.setTextSizeIndex(index);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateProgress());
  }

  void _openQuiz() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuizScreen(
          text: widget.text,
          subjectName: widget.subjectName,
          services: widget.services,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.subjectName),
        actions: [
          PopupMenuButton<int>(
            icon: const Icon(Icons.format_size),
            tooltip: 'Tamanho do texto',
            onSelected: _setTextSize,
            itemBuilder: (_) => [
              for (var i = 0; i < _textSizes.length; i++)
                CheckedPopupMenuItem(
                  value: i,
                  checked: i == _textSize,
                  child: Text(_textSizeNames[i]),
                ),
            ],
          ),
        ],
        // The thin line that fills up as the student reads.
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: LinearProgressIndicator(value: _progress, minHeight: 3),
        ),
      ),
      body: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              text.title,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              '${text.credit} · ${text.readingTimeMin} min',
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 24),
            for (final paragraph in text.paragraphs)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  paragraph,
                  textAlign: TextAlign.justify,
                  style: TextStyle(
                    fontSize: _textSizes[_textSize],
                    height: 1.5,
                    color: Colors.black87,
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _unlocked ? _openQuiz : null,
                  child: Text(
                    _unlocked
                        ? 'Responder questionário'
                        : 'Leia até o fim para liberar',
                  ),
                ),
              ),
              if (!_unlocked) ...[
                const SizedBox(height: 8),
                Text(
                  '${(_progress * 100).round()}% lido · cerca de '
                  '${minutesLeft(text.readingTimeMin, _progress)} min restantes',
                  style: const TextStyle(color: Colors.black54),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
