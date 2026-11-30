import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../models/user_model.dart';

class AuthException implements Exception {
  final String message;
  AuthException(this.message);

  @override
  String toString() => message;
}

class AuthService {
  // Messages shown to the student. Technical details go to debugPrint instead.
  static const _invalidCredentials = 'E-mail/usuário ou senha incorretos. Tente novamente.';
  static const _profileLoadError =
      'Não foi possível carregar seu perfil. Verifique sua conexão e tente novamente.';
  static const _profileSaveError =
      'Não foi possível salvar as alterações. Verifique sua conexão e tente novamente.';

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  AuthService({
    FirebaseAuth? auth, FirebaseFirestore? firestore
    }) : _auth = auth ?? FirebaseAuth.instance,
         _firestore = firestore ?? FirebaseFirestore.instance;

  Stream <User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<bool> isUsernameAvailable(String username) async {
    final normalized = username.trim().toLowerCase();

    final userQuery = await _firestore
        .collection('users')
        .where('username', isEqualTo: normalized)
        .limit(1)
        .get();

    if(userQuery.docs.isNotEmpty) return false;

    final legacyQuery = await _firestore
        .collection('usuarios')
        .where('nome_usuario', isEqualTo: normalized)
        .limit(1)
        .get();

    return legacyQuery.docs.isEmpty;
  }

  Future<UserModel> register({
    required String name,
    required String username,
    required String email,
    required String password,
    UserRole role = UserRole.student,
  }) async {
    final cleanUsername = username.trim().toLowerCase();
    final cleanEmail = email.trim().toLowerCase();

    final isAvailable = await isUsernameAvailable(cleanUsername);
    if(!isAvailable) {
      throw AuthException('Este nome de usuário já está em uso. Tente outro.');
    }

    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password, // exactly as typed: spaces are valid characters
      );

      final uid = userCredential.user!.uid;

      final userModel = UserModel(
        uid: uid,
        name: name.trim(),
        username: cleanUsername,
        email: cleanEmail,
        // Teachers can't self-promote: an admin changes teacher_pending to teacher.
        role: role == UserRole.teacher ? UserRole.teacherPending : role,
      );

      try {
        await _firestore.collection('users').doc(uid).set(userModel.toMap());
      } catch (_) {
        // Don't leave a login without a profile: remove the account so the
        // student can just try again with the same e-mail.
        try {
          await userCredential.user?.delete();
        } catch (_) {
          // Best effort: the original error is the one to report.
        }
        rethrow;
      }

      return userModel;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseAuthError(e));
    } catch (e) {
      debugPrint('AuthService.register failed: $e');
      throw AuthException(
          'Não foi possível concluir o cadastro. Verifique sua conexão e tente novamente.');
    }
  }

  Future<UserCredential> login({
    required String identifier,
    required String password,
  }) async {
    final cleanInput = identifier.trim();

    String resolvedEmail = cleanInput;

    try{
      if(!cleanInput.contains('@')) {
        final normalizedUsername = cleanInput.toLowerCase();

        final userQuery = await _firestore
            .collection('users')
            .where('username', isEqualTo: normalizedUsername)
            .limit(1)
            .get();

        final legacyQuery = userQuery.docs.isEmpty
            ? await _firestore
                .collection('usuarios')
                .where('nome_usuario', isEqualTo: normalizedUsername)
                .limit(1)
                .get()
            : null;

        final matchedDocs = userQuery.docs.isNotEmpty ? userQuery.docs : legacyQuery?.docs ?? [];

        if(matchedDocs.isEmpty) {
          // Same message as a wrong password: never reveal whether a username exists.
          throw AuthException(_invalidCredentials);
        }

        resolvedEmail = matchedDocs.first.data()['email'] as String;
    }

    return await _auth.signInWithEmailAndPassword(
      email: resolvedEmail,
      password: password,
    );
  } on FirebaseAuthException catch (e) {
    throw AuthException(_mapFirebaseAuthError(e));
  } on AuthException {
    rethrow;
  } catch (e) {
    debugPrint('AuthService.login failed: $e');
    throw AuthException('Não foi possível entrar. Verifique sua conexão e tente novamente.');
  }
}
  
  Future<void> sendPasswordResetEmail(String email) async {
    try{
      await _auth.sendPasswordResetEmail(email: email.trim().toLowerCase());
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseAuthError(e));
    } catch (e) {
      debugPrint('AuthService.sendPasswordResetEmail failed: $e');
      throw AuthException(
          'Não foi possível enviar o e-mail de recuperação. Verifique sua conexão e tente novamente.');
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
  }

  String _mapFirebaseAuthError(FirebaseAuthException e) {
    switch (e.code){
      // With e-mail enumeration protection (on by default), Firebase returns
      // 'invalid-credential' for both a wrong password and an unknown e-mail.
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return _invalidCredentials;
      case 'invalid-email':
        return 'O e-mail informado não é válido.';
      case 'network-request-failed':
        return 'Sem conexão com a internet. Verifique sua rede e tente novamente.';
      case 'email-already-in-use':
        return 'O e-mail fornecido já está em uso. Tente outro.';
      case 'weak-password':
        return 'A senha fornecida é muito fraca. Tente uma senha mais forte.';
      case 'user-disabled':
        return 'Esta conta de usuário foi desativada.';
      case 'too-many-requests':
        return 'Muitas tentativas de login falharam. Tente novamente mais tarde.';
      default:
        debugPrint('Unmapped FirebaseAuthException: ${e.code} ${e.message}');
        return 'Ocorreu um erro inesperado. Tente novamente.';
    }
}
  /// Emits the profile whenever users/{uid} changes, and null while it doesn't
  /// exist yet (right after sign-up, before the document is written).
  Stream<UserModel?> watchUserProfile(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((doc) {
      final data = doc.data();
      if (!doc.exists || data == null) return null;
      return UserModel.fromMap(data, doc.id);
    });
  }

  Future<UserModel?> getUserProfile(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        return UserModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } on FirebaseException catch (e) {
      debugPrint('AuthService.getUserProfile failed: $e');
      throw AuthException(_profileLoadError);
    } catch (e) {
      debugPrint('AuthService.getUserProfile failed: $e');
      throw AuthException(_profileLoadError);
    }
  }

  Future<UserModel> updateUserProfile({
    required String uid,
    required String name,
    required String username,
    String? currentUsername,
  }) async {
    final cleanName = name.trim();
    final cleanUsername = username.trim().toLowerCase();
    // 1. Validações básicas de preenchimento
    if (cleanName.isEmpty) {
      throw AuthException('O nome não pode ficar vazio.');
    }
    if (cleanUsername.isEmpty) {
      throw AuthException('O nome de usuário não pode ficar vazio.');
    }
    // 2. Se o username foi alterado, valida disponibilidade no Firestore (Regra da Issue #1)
    final normalizedCurrent = currentUsername?.trim().toLowerCase();
    if (normalizedCurrent != cleanUsername) {
      final isAvailable = await isUsernameAvailable(cleanUsername);
      if (!isAvailable) {
        throw AuthException('O nome de usuário "@$cleanUsername" já está em uso. Tente outro!');
      }
    }
    try {
      // 3. Salva no Firestore mesclando com os dados já existentes
      final userDocRef = _firestore.collection('users').doc(uid);
      await userDocRef.set({
        'name': cleanName,
        'username': cleanUsername,
      }, SetOptions(merge: true));
      // 4. Sincroniza o displayName no Firebase Auth
      await _auth.currentUser?.updateDisplayName(cleanName);
      // 5. Retorna o perfil atualizado
      final updatedProfile = await getUserProfile(uid);
      if (updatedProfile != null) {
        return updatedProfile;
      }
      return UserModel(
        uid: uid,
        name: cleanName,
        username: cleanUsername,
        email: _auth.currentUser?.email ?? '',
      );
    } on AuthException {
      rethrow;
    } on FirebaseException catch (e) {
      debugPrint('AuthService.updateUserProfile failed: $e');
      throw AuthException(_profileSaveError);
    } catch (e) {
      debugPrint('AuthService.updateUserProfile failed: $e');
      throw AuthException(_profileSaveError);
    }
  }
}