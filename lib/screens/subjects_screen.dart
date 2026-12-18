import 'package:flutter/material.dart';

import '../models/subject_model.dart';
import '../services/auth_service.dart';
import '../services/student_services.dart';
import '../widgets/error_view.dart';
import 'profile_screen.dart';
import 'progress_screen.dart';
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
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProgressScreen(services: widget.services),
                ),
              );
            },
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
          return ListView.separated(
            itemCount: subjects.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final subject = subjects[index];
              return ListTile(
                title: Text(subject.name, style: const TextStyle(fontSize: 16)),
                trailing: const Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                  color: Colors.grey,
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      settings: const RouteSettings(
                        name: SubjectTextsScreen.routeName,
                      ),
                      builder: (_) => SubjectTextsScreen(
                        subject: subject,
                        services: widget.services,
                      ),
                    ),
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
