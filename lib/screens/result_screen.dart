import 'package:flutter/material.dart';

/// "Resultado" (BL-08). Minimal for now; 8e adds the grade (nota), the
/// review of each question, "Refazer" and "Próximo texto".
class ResultScreen extends StatelessWidget {
  final String textTitle;
  final int correct;
  final int total;

  const ResultScreen({
    super.key,
    required this.textTitle,
    required this.correct,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Resultado')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(textTitle, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 16),
              Text(
                'Você acertou $correct de $total',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                // Back to the first screen of the app: Matérias.
                onPressed: () =>
                    Navigator.of(context).popUntil((route) => route.isFirst),
                child: const Text('Voltar às matérias'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
