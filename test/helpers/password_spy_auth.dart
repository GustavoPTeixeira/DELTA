import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';

/// A fake FirebaseAuth that remembers the last password it received.
class PasswordSpyAuth extends MockFirebaseAuth {
  String? lastPassword;

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    lastPassword = password;
    return super.signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    lastPassword = password;
    return super.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  }
}
