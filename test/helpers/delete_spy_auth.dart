import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';

/// A user that remembers whether delete() was called.
// User is marked @immutable, but a spy needs a field that changes
// (MockUser itself has mutable fields too). Fine for a test helper.
// ignore: must_be_immutable
class DeleteSpyUser extends MockUser {
  DeleteSpyUser() : super(uid: 'new-user', email: 'maria@delta.edu');

  bool deleted = false;

  @override
  Future<void> delete() async {
    deleted = true;
  }
}

/// A fake FirebaseAuth whose sign-up always returns the same [DeleteSpyUser].
class DeleteSpyAuth extends MockFirebaseAuth {
  final user = DeleteSpyUser();

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async =>
      _SpyCredential(user);
}

/// The minimum a UserCredential needs: just the user.
class _SpyCredential implements UserCredential {
  _SpyCredential(this.user);

  @override
  final User user;
  @override
  AdditionalUserInfo? get additionalUserInfo => null;
  @override
  AuthCredential? get credential => null;
}
