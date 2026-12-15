import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  // Web client ID (client_type 3) dari google-services.json.
  static const String _serverClientId =
      '916953063146-v0q5n2e2svjuu6sjqbk71voa2gc08n4p.apps.googleusercontent.com';

  static bool _googleInitialized = false;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<UserCredential> register({
    required String username,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'Akun berhasil dibuat, tetapi data pengguna tidak ditemukan.',
      );
    }

    await user.updateDisplayName(username.trim());
    await _firestore.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'username': username.trim(),
      'email': email.trim(),
      'photoUrl': user.photoURL,
      'provider': 'password',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    return credential;
  }

  /// Kredensial Google (Android/iOS) lewat login native. Dipakai untuk login
  /// dan untuk autentikasi ulang (mis. sebelum hapus akun).
  Future<AuthCredential> googleAuthCredential() async {
    final signIn = GoogleSignIn.instance;
    if (!_googleInitialized) {
      await signIn.initialize(serverClientId: _serverClientId);
      _googleInitialized = true;
    }

    final GoogleSignInAccount account;
    try {
      account = await signIn.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw FirebaseAuthException(
          code: 'popup-closed-by-user',
          message: 'Login Google dibatalkan.',
        );
      }
      rethrow;
    }

    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw FirebaseAuthException(
        code: 'invalid-credential',
        message: 'Token Google tidak ditemukan.',
      );
    }

    return GoogleAuthProvider.credential(idToken: idToken);
  }

  Future<UserCredential> _googleCredential() async {
    // Web: tetap pakai popup.
    if (kIsWeb) {
      final provider = GoogleAuthProvider()
        ..addScope('email')
        ..setCustomParameters({'prompt': 'select_account'});
      return _auth.signInWithPopup(provider);
    }

    // Android/iOS: login Google native (tanpa browser).
    return _auth.signInWithCredential(await googleAuthCredential());
  }

  Future<UserCredential> signInWithGoogle() async {
    final credential = await _googleCredential();
    final user = credential.user;

    if (user != null) {
      final userDoc = _firestore.collection('users').doc(user.uid);
      final snapshot = await userDoc.get();
      await userDoc.set({
        'uid': user.uid,
        'username': user.displayName ?? 'Pengguna MYDVA',
        'email': user.email,
        'photoUrl': user.photoURL,
        'provider': 'google',
        if (!snapshot.exists) 'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    return credential;
  }

  Future<void> sendPasswordResetEmail(String email) {
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> signOut() async {
    if (!kIsWeb && _googleInitialized) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    await _auth.signOut();
  }
}