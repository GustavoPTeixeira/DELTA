import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:delta_app/models/user_model.dart';
import 'package:delta_app/services/auth_service.dart';

import 'helpers/delete_spy_auth.dart';
import 'helpers/password_spy_auth.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late MockFirebaseAuth auth;
  late AuthService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    auth = MockFirebaseAuth();
    service = AuthService(auth: auth, firestore: firestore);
  });

  group('AuthService.register roles (BL-19)', () {
    test(
      'a sign-up as Professor is stored as teacher_pending, never teacher',
      () async {
        final created = await service.register(
          name: 'Rita Lopes',
          username: 'rita',
          email: 'rita@delta.edu',
          password: 'segredo123',
          role: UserRole.teacher,
        );

        final doc = await firestore.collection('users').doc(created.uid).get();
        expect(doc.data()!['role'], 'teacher_pending');
        expect(created.isPendingTeacher, isTrue);
        expect(created.isTeacher, isFalse);
      },
    );

    test('a student sign-up is stored as student', () async {
      final created = await service.register(
        name: 'Maria Souza',
        username: 'maria',
        email: 'maria@delta.edu',
        password: 'segredo123',
      );

      final doc = await firestore.collection('users').doc(created.uid).get();
      expect(doc.data()!['role'], 'student');
    });

    test(
      'sign-up reserves the username in usernames/{username} (BL-02)',
      () async {
        final created = await service.register(
          name: 'Maria Souza',
          username: 'Maria',
          email: 'maria@delta.edu',
          password: 'segredo123',
        );

        final reserved = await firestore
            .collection('usernames')
            .doc('maria')
            .get();
        expect(reserved.exists, isTrue);
        expect(reserved.data(), {'uid': created.uid});
      },
    );
  });

  group('AuthService.watchUserProfile (BL-19)', () {
    test('emits null until the profile exists, then the profile', () async {
      final emissions = <UserModel?>[];
      final subscription = service.watchUserProfile('u1').listen(emissions.add);

      await pumpEventQueue();
      expect(emissions, [isNull]);

      await firestore.collection('users').doc('u1').set({
        'name': 'Rita Lopes',
        'username': 'rita',
        'email': 'rita@delta.edu',
        'role': 'teacher',
      });
      await pumpEventQueue();

      expect(emissions.last?.isTeacher, isTrue);
      await subscription.cancel();
    });

    test(
      'reflects an admin promotion from teacher_pending to teacher',
      () async {
        final users = firestore.collection('users');
        await users.doc('u2').set({'name': 'Rita', 'role': 'teacher_pending'});

        final emissions = <UserModel?>[];
        final subscription = service
            .watchUserProfile('u2')
            .listen(emissions.add);
        await pumpEventQueue();
        expect(emissions.last?.isPendingTeacher, isTrue);

        await users.doc('u2').update({'role': 'teacher'});
        await pumpEventQueue();
        expect(emissions.last?.isTeacher, isTrue);

        await subscription.cancel();
      },
    );
  });

  group('AuthService.login errors (BL-01)', () {
    const genericError = 'E-mail/usuário ou senha incorretos. Tente novamente.';

    for (final code in [
      'invalid-credential',
      'wrong-password',
      'user-not-found',
    ]) {
      test('"$code" shows the generic pt-BR message', () async {
        // Makes the fake FirebaseAuth fail the next sign-in with this code.
        whenCalling(Invocation.method(#signInWithEmailAndPassword, null))
            .on(auth)
            .thenThrow(FirebaseAuthException(code: code));

        await expectLater(
          service.login(email: 'maria@delta.edu', password: 'errada'),
          throwsA(
            isA<AuthException>().having(
              (e) => e.message,
              'message',
              genericError,
            ),
          ),
        );
      });
    }
  });

  group('Passwords are sent exactly as typed (BL-01)', () {
    late PasswordSpyAuth spyAuth;
    late AuthService spyService;

    setUp(() {
      spyAuth = PasswordSpyAuth();
      spyService = AuthService(auth: spyAuth, firestore: firestore);
    });

    test('register keeps leading and trailing spaces', () async {
      await spyService.register(
        name: 'Maria',
        username: 'maria',
        email: 'maria@delta.edu',
        password: ' minhaSenha ',
      );
      expect(spyAuth.lastPassword, ' minhaSenha ');
    });

    test('login keeps leading and trailing spaces', () async {
      await spyService.login(
        email: 'maria@delta.edu',
        password: ' minhaSenha ',
      );
      expect(spyAuth.lastPassword, ' minhaSenha ');
    });
  });

  group(
    'A failed profile write does not leave an orphaned account (BL-01)',
    () {
      test(
        'the Auth account is deleted and a pt-BR message is shown',
        () async {
          final spyAuth = DeleteSpyAuth();
          // Rules that refuse every write, like Firestore being down or rejecting it.
          final failingFirestore = FakeFirebaseFirestore(
            securityRules: '''
service cloud.firestore {
  match /databases/{database}/documents {
    match /{document=**} {
      allow read: if true;
      allow write: if false;
    }
  }
}''',
          );
          final service = AuthService(
            auth: spyAuth,
            firestore: failingFirestore,
          );

          await expectLater(
            service.register(
              name: 'Maria',
              username: 'maria',
              email: 'maria@delta.edu',
              password: 'segredo123',
            ),
            throwsA(
              isA<AuthException>().having(
                (e) => e.message,
                'message',
                'Não foi possível concluir o cadastro. Verifique sua conexão e tente novamente.',
              ),
            ),
          );
          expect(spyAuth.user.deleted, isTrue);
        },
      );
    },
  );

  group('User-facing messages are pt-BR and reveal nothing (BL-01)', () {
    test('login never reads Firestore before signing in (BL-02)', () async {
      // Rules that refuse every read: if login still looked anything up, it would fail.
      final lockedFirestore = FakeFirebaseFirestore(
        securityRules: '''
service cloud.firestore {
  match /databases/{database}/documents {
    match /{document=**} { allow read, write: if false; }
  }
}''',
      );
      final service = AuthService(auth: auth, firestore: lockedFirestore);

      await service.login(email: 'maria@delta.edu', password: 'segredo123');
      expect(auth.currentUser, isNotNull);
    });

    test('a taken username on sign-up is explained in pt-BR', () async {
      // BL-02: a username is taken when usernames/{username} exists.
      await firestore.collection('usernames').doc('maria').set({'uid': 'u1'});

      await expectLater(
        service.register(
          name: 'Maria',
          username: 'Maria',
          email: 'outra@delta.edu',
          password: 'segredo123',
        ),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'Este nome de usuário já está em uso. Tente outro.',
          ),
        ),
      );
    });

    test(
      "an unmapped Firebase error never shows Firebase's English text",
      () async {
        whenCalling(Invocation.method(#signInWithEmailAndPassword, null))
            .on(auth)
            .thenThrow(
              FirebaseAuthException(
                code: 'internal-error',
                message: 'An internal error has occurred.',
              ),
            );

        await expectLater(
          service.login(email: 'maria@delta.edu', password: 'segredo123'),
          throwsA(
            isA<AuthException>().having(
              (e) => e.message,
              'message',
              'Ocorreu um erro inesperado. Tente novamente.',
            ),
          ),
        );
      },
    );

    test('no connection shows a pt-BR network message', () async {
      whenCalling(Invocation.method(#signInWithEmailAndPassword, null))
          .on(auth)
          .thenThrow(FirebaseAuthException(code: 'network-request-failed'));

      await expectLater(
        service.login(email: 'maria@delta.edu', password: 'segredo123'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'Sem conexão com a internet. Verifique sua rede e tente novamente.',
          ),
        ),
      );
    });
  });

  group('Changing the username moves the reservation (BL-02)', () {
    setUp(() async {
      await firestore.collection('users').doc('ana').set({
        'name': 'Ana',
        'username': 'ana',
      });
      await firestore.collection('usernames').doc('ana').set({'uid': 'ana'});
    });

    test('renaming reserves the new name and frees the old one', () async {
      await service.updateUserProfile(
        uid: 'ana',
        name: 'Ana',
        username: 'ana.souza',
        currentUsername: 'ana',
      );

      final usernames = firestore.collection('usernames');
      expect((await usernames.doc('ana.souza').get()).data(), {'uid': 'ana'});
      expect((await usernames.doc('ana').get()).exists, isFalse);
    });

    test('renaming to a taken name is refused and keeps the old one', () async {
      await firestore.collection('usernames').doc('joao').set({'uid': 'joao'});

      await expectLater(
        service.updateUserProfile(
          uid: 'ana',
          name: 'Ana',
          username: 'joao',
          currentUsername: 'ana',
        ),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'O nome de usuário "@joao" já está em uso. Tente outro!',
          ),
        ),
      );
      expect(
        (await firestore.collection('usernames').doc('ana').get()).data(),
        {'uid': 'ana'},
      );
    });
  });
}
