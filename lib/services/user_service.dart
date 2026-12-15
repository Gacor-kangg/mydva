import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/cloudinary_config.dart';

/// Hasil penyegaran data akun setelah aplikasi kembali ke layar depan.
enum AccountRefreshStatus { unchanged, emailChanged, sessionExpired }

class AccountRefreshResult {
  const AccountRefreshResult(this.status, {this.newEmail});
  final AccountRefreshStatus status;

  /// Email baru yang sedang menunggu verifikasi / baru saja terverifikasi.
  final String? newEmail;
}

/// Membaca dan memperbarui profil pengguna pada Firebase Auth + Firestore.
class UserService {
  static const String _pendingEmailKey = 'pending_email_change';

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  UserService({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  static const String fallbackUsername = 'Pengguna MYDVA';
  String? get currentUid => _auth.currentUser?.uid;

  Future<Map<String, dynamic>> getCurrentProfile() async {
    final user = _auth.currentUser;

    if (user == null) {
      return {
        'username': fallbackUsername,
        'bio': '',
        'photoUrl': null,
      };
    }

    final snapshot =
        await _firestore.collection('users').doc(user.uid).get();

    final data = snapshot.data() ?? <String, dynamic>{};

    final emailName = user.email != null && user.email!.contains('@')
        ? user.email!.split('@').first
        : fallbackUsername;

    final username = _nonEmpty(data['username']) ??
        _nonEmpty(user.displayName) ??
        emailName;

    final photoUrl = _nonEmpty(user.photoURL) ??
        _nonEmpty(data['photoUrl']);

    await _syncPublicProfile(
      uid: user.uid,
      username: username,
      photoUrl: photoUrl,
    );

    return {
      ...data,
      'uid': user.uid,
      'username': username,
      'email': user.email ?? data['email'],
      'photoUrl': photoUrl,
      'bio': data['bio']?.toString() ?? '',
    };
  }
  /// Stream URL foto profil user yang sedang login. Emit ulang setiap kali
  /// foto diubah atau dihapus, sehingga halaman lain (mis. Home) ikut
  /// diperbarui tanpa perlu dimuat ulang. Bernilai null jika tidak ada foto.
  Stream<String?> watchPhotoUrl() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value(null);
    return _firestore.collection('users').doc(user.uid).snapshots().map((doc) {
      final fromDb = doc.data()?['photoUrl']?.toString().trim();
      if (fromDb != null && fromDb.isNotEmpty) return fromDb;
      final fromAuth = _auth.currentUser?.photoURL?.trim();
      return (fromAuth != null && fromAuth.isNotEmpty) ? fromAuth : null;
    });
  }

  Future<String> getCurrentUsername() async => (await getCurrentProfile())['username']?.toString() ?? fallbackUsername;

  Future<void> updateProfile({required String username, required String bio}) async {
    final user = _requireUser();
    final cleanName = username.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Username tidak boleh kosong.');
    }

    await user.updateDisplayName(cleanName);

    final photoUrl = _nonEmpty(user.photoURL);

    await _firestore.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'username': cleanName,
      'email': user.email,
      'photoUrl': photoUrl,
      'bio': bio.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await _firestore.collection('public_profiles').doc(user.uid).set({
      'uid': user.uid,
      'username': cleanName,
      if (photoUrl != null) 'photoUrl': photoUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await user.reload();

  }

  Future<String> uploadProfilePhoto(
    Uint8List bytes, {
    required String fileName,
  }) async {
    final user = _requireUser();
    if (bytes.isEmpty) throw Exception('File foto kosong.');

    // Validasi format dilakukan di aplikasi karena preset Cloudinary tidak
    // menyediakan pembatasan format pada konfigurasi yang digunakan.
    final extension = fileName.split('.').last.toLowerCase();
    if (!{'jpg', 'jpeg', 'png'}.contains(extension)) {
      throw Exception('Format foto harus JPG, JPEG, atau PNG.');
    }

    final isJpeg = bytes.length >= 3 &&
        bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
    final isPng = bytes.length >= 8 &&
        bytes[0] == 0x89 && bytes[1] == 0x50 &&
        bytes[2] == 0x4E && bytes[3] == 0x47 &&
        bytes[4] == 0x0D && bytes[5] == 0x0A &&
        bytes[6] == 0x1A && bytes[7] == 0x0A;
    if (!isJpeg && !isPng) {
      throw Exception('Isi file bukan gambar JPG/JPEG atau PNG yang valid.');
    }
    if (bytes.length > 5 * 1024 * 1024) {
      throw Exception('Ukuran foto maksimal 5 MB.');
    }
    if (CloudinaryConfig.cloudName.isEmpty ||
        CloudinaryConfig.uploadPreset.isEmpty) {
      throw Exception(
        'Konfigurasi Cloudinary belum diisi. Tambahkan CLOUDINARY_CLOUD_NAME '
        'dan CLOUDINARY_UPLOAD_PRESET ke env.json, lalu jalankan ulang aplikasi.',
      );
    }

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/${CloudinaryConfig.cloudName}/image/upload',
    );
    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = CloudinaryConfig.uploadPreset
      ..files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: 'profile_${user.uid}_${DateTime.now().millisecondsSinceEpoch}.$extension',
      ));

    final streamedResponse = await request.send().timeout(
      const Duration(seconds: 60),
    );
    final response = await http.Response.fromStream(streamedResponse);
    final Map<String, dynamic> result = jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = result['error'] is Map
          ? result['error']['message']?.toString()
          : null;
      throw Exception(message ?? 'Cloudinary gagal mengunggah foto (${response.statusCode}).');
    }

    final url = result['secure_url']?.toString();
    if (url == null || url.isEmpty) {
      throw Exception('Cloudinary tidak mengembalikan URL foto.');
    }

    await user.updatePhotoURL(url);
    await _firestore.collection('users').doc(user.uid).set({
      'photoUrl': url,
      'photoProvider': 'cloudinary',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await _firestore.collection('public_profiles').doc(user.uid).set({
      'uid': user.uid,
      'photoUrl': url,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await user.reload();
    return url;
  }

  Future<void> removeProfilePhoto() async {
    final user = _requireUser();
    // Unsigned upload tidak memiliki izin untuk menghapus aset Cloudinary.
    // Hapus referensinya dari profil; file lama tetap berada di Cloudinary.
    await user.updatePhotoURL(null);
    await _firestore.collection('users').doc(user.uid).set({
      'photoUrl': FieldValue.delete(),
      'photoProvider': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await _firestore.collection('public_profiles').doc(user.uid).set({
      'photoUrl': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await user.reload();
  }

  Future<void> changeEmail({required String newEmail, required String currentPassword}) async {
    final user = _requireUser();
    final email = newEmail.trim();
    if (email.isEmpty || !email.contains('@')) throw ArgumentError('Alamat email tidak valid.');
    final hasPasswordProvider = user.providerData.any((p) => p.providerId == 'password');
    if (!hasPasswordProvider) {
      throw FirebaseAuthException(code: 'reauthentication-required', message: 'Akun ini tidak menggunakan login email/password. Silakan login ulang dengan penyedia akun sebelum mengganti email.');
    }
    final credential = EmailAuthProvider.credential(email: user.email ?? '', password: currentPassword);
    await user.reauthenticateWithCredential(credential);
    await user.verifyBeforeUpdateEmail(email);
    (await SharedPreferences.getInstance()).setString(_pendingEmailKey, email);
    await _firestore.collection('users').doc(user.uid).set({
      'pendingEmail': email, 'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<AccountRefreshResult>? _refreshing;

  /// Memuat ulang data akun dari server (mis. setelah email diverifikasi dari
  /// link di inbox). Jika email berubah, dokumen `users` ikut disinkronkan.
  /// Bila sesi sudah tidak valid, hasilnya `sessionExpired` (pemanggil yang
  /// memutuskan cara menampilkannya sebelum keluar). Panggilan bersamaan
  /// berbagi satu proses dan satu hasil.
  Future<AccountRefreshResult> refreshCurrentUser() {
    return _refreshing ??=
        _doRefreshCurrentUser().whenComplete(() => _refreshing = null);
  }

  Future<AccountRefreshResult> _doRefreshCurrentUser() async {
    const unchanged = AccountRefreshResult(AccountRefreshStatus.unchanged);
    final before = _auth.currentUser;
    if (before == null) return unchanged;
    final oldEmail = before.email;
    final prefs = await SharedPreferences.getInstance();

    try {
      await before.reload();
      await _auth.currentUser?.getIdToken(true);
    } on FirebaseAuthException catch (e) {
      // Setelah email berganti, Firebase dapat mencabut token lama sehingga
      // sesi tidak lagi valid dan pengguna perlu login ulang.
      const invalidSession = {
        'user-token-expired',
        'invalid-user-token',
        'user-not-found',
        'user-disabled',
      };
      if (invalidSession.contains(e.code)) {
        return AccountRefreshResult(
          AccountRefreshStatus.sessionExpired,
          newEmail: prefs.getString(_pendingEmailKey),
        );
      }
      return unchanged;
    } catch (_) {
      return unchanged;
    }

    final fresh = _auth.currentUser;
    final newEmail = fresh?.email;
    if (fresh == null || newEmail == null || newEmail == oldEmail) {
      return unchanged;
    }

    await prefs.remove(_pendingEmailKey);
    try {
      await _firestore.collection('users').doc(fresh.uid).set({
        'email': newEmail,
        'pendingEmail': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
    return AccountRefreshResult(
      AccountRefreshStatus.emailChanged,
      newEmail: newEmail,
    );
  }

  User _requireUser() => _auth.currentUser ?? (throw FirebaseAuthException(code: 'not-signed-in', message: 'Silakan login terlebih dahulu.'));
  String? _nonEmpty(dynamic value) => value is String && value.trim().isNotEmpty ? value.trim() : null;

  Stream<String?> watchPublicPhotoUrl(String uid) {
    final cleanUid = uid.trim();

    if (cleanUid.isEmpty) {
      return Stream.value(null);
    }

    return _firestore
        .collection('public_profiles')
        .doc(cleanUid)
        .snapshots()
        .map((doc) {
      final photoUrl = doc.data()?['photoUrl']?.toString().trim();

      return photoUrl != null && photoUrl.isNotEmpty
          ? photoUrl
          : null;
    });
  }

  Future<void> _syncPublicProfile({
    required String uid,
    required String username,
    String? photoUrl,
  }) async {
    final ref = _firestore.collection('public_profiles').doc(uid);
    final snapshot = await ref.get();
    final data = snapshot.data() ?? <String, dynamic>{};

    final updates = <String, dynamic>{};

    if (!snapshot.exists) {
      updates['uid'] = uid;
      updates['username'] = username;
    } else if (_nonEmpty(data['username']) != username) {
      updates['username'] = username;
    }

    if (photoUrl != null &&
        _nonEmpty(data['photoUrl']) != photoUrl) {
      updates['photoUrl'] = photoUrl;
    }

    if (updates.isNotEmpty) {
      updates['updatedAt'] = FieldValue.serverTimestamp();
      await ref.set(updates, SetOptions(merge: true));
    }
  }
}