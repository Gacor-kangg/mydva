import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_service.dart';

/// Cara pengguna masuk, menentukan bentuk autentikasi ulang sebelum hapus akun.
enum SignInMethod { password, google, other }

/// Menghapus akun beserta data pengguna.
///
/// Urutan: autentikasi ulang -> hapus data di Firestore -> hapus akun
/// Firebase Auth. Bila penghapusan data gagal, akun Auth TIDAK dihapus sehingga
/// pengguna bisa mengulang.
///
/// Tidak ikut terhapus: foto profil di Cloudinary (unggahan unsigned tidak bisa
/// dihapus dari aplikasi) dan laporan yang pernah dikirim pengguna (arsip
/// moderasi, hanya berisi id konten dan alasan).
class AccountService {
  AccountService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    AuthService? authService,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance,
        _authService = authService ?? AuthService();

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final AuthService _authService;

  static const int _batchSize = 400;

  SignInMethod get signInMethod {
    final providers = _auth.currentUser?.providerData.map((p) => p.providerId);
    if (providers == null) return SignInMethod.other;
    if (providers.contains('password')) return SignInMethod.password;
    if (providers.contains('google.com')) return SignInMethod.google;
    return SignInMethod.other;
  }

  /// [password] wajib untuk akun email/password. Akun Google akan membuka
  /// pemilih akun Google untuk konfirmasi.
  Future<void> deleteAccount({String? password}) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Silakan login terlebih dahulu.');
    final uid = user.uid;

    await _reauthenticate(user, password);

    try {
      await _deleteUserData(uid);
    } catch (error) {
      // Log asli (mis. tautan pembuatan indeks Firestore) untuk pengembang.
      debugPrint('Hapus data pengguna gagal: $error');
      rethrow;
    }

    await user.delete();

    // Bersihkan sisa lokal; abaikan kegagalan.
    try {
      await _authService.signOut();
    } catch (_) {}
    try {
      (await SharedPreferences.getInstance()).remove('pending_email_change');
    } catch (_) {}
  }

  // ---------------------------------------------------------------
  // Autentikasi ulang
  // ---------------------------------------------------------------

  Future<void> _reauthenticate(User user, String? password) async {
    switch (signInMethod) {
      case SignInMethod.password:
        if (password == null || password.isEmpty) {
          throw Exception('Masukkan password Anda untuk melanjutkan.');
        }
        final email = user.email;
        if (email == null) throw Exception('Email akun tidak ditemukan.');
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: email, password: password),
        );
        return;

      case SignInMethod.google:
        if (kIsWeb) {
          await user.reauthenticateWithPopup(GoogleAuthProvider());
        } else {
          await user.reauthenticateWithCredential(
            await _authService.googleAuthCredential(),
          );
        }
        return;

      case SignInMethod.other:
        throw Exception(
          'Metode login akun ini belum didukung untuk hapus akun.',
        );
    }
  }

  // ---------------------------------------------------------------
  // Penghapusan data
  // ---------------------------------------------------------------

  Future<void> _deleteUserData(String uid) async {
    // 1. Tanda "Helpful" milik pengguna pada review orang lain (best-effort).
    await _removeHelpfulMarks(uid);

    // 2. Diskusi milik pengguna, termasuk semua balasan di dalamnya.
    final discussions = await _db
        .collectionGroup('discussions')
        .where('uid', isEqualTo: uid)
        .get();
    for (final discussion in discussions.docs) {
      await _deleteAll(discussion.reference.collection('replies'));
      await discussion.reference.delete();
    }

    // 3. Balasan, review, dan rating milik pengguna di tempat lain.
    await _deleteQuery(
      _db.collectionGroup('replies').where('uid', isEqualTo: uid),
    );
    await _deleteQuery(
      _db.collectionGroup('reviews').where('uid', isEqualTo: uid),
    );
    await _deleteQuery(
      _db.collectionGroup('ratings').where('uid', isEqualTo: uid),
    );

    // 4. Data pribadi pengguna.
    final userRef = _db.collection('users').doc(uid);
    await _deleteAll(userRef.collection('mylist'));
    await _deleteAll(userRef.collection('blocked'));
    await _deleteAll(userRef.collection('hidden'));
    await userRef.delete();
    await _db.collection('public_profiles').doc(uid).delete();
  }

  /// Hapus uid pengguna dari `helpfulBy`. Butuh indeks; bila belum ada,
  /// langkah ini dilewati karena hanya menyisakan uid anonim di daftar.
  Future<void> _removeHelpfulMarks(String uid) async {
    try {
      final marked = await _db
          .collectionGroup('reviews')
          .where('helpfulBy', arrayContains: uid)
          .get();
      for (var i = 0; i < marked.docs.length; i += _batchSize) {
        final batch = _db.batch();
        for (final doc in marked.docs.skip(i).take(_batchSize)) {
          batch.update(doc.reference, {
            'helpfulBy': FieldValue.arrayRemove([uid]),
          });
        }
        await batch.commit();
      }
    } catch (error) {
      debugPrint('Lewati pembersihan helpfulBy: $error');
    }
  }

  Future<void> _deleteAll(CollectionReference<Map<String, dynamic>> ref) =>
      _deleteQuery(ref);

  /// Hapus semua dokumen hasil [query], per batch.
  Future<void> _deleteQuery(Query<Map<String, dynamic>> query) async {
    while (true) {
      final snapshot = await query.limit(_batchSize).get();
      if (snapshot.docs.isEmpty) return;

      final batch = _db.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      if (snapshot.docs.length < _batchSize) return;
    }
  }
}
