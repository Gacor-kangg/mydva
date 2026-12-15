import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Alasan laporan. [name] dipakai sebagai nilai yang disimpan di Firestore.
enum ReportReason {
  spam,
  harassment,
  inappropriate,
  spoiler,
  other;

  String get label {
    switch (this) {
      case ReportReason.spam:
        return 'Spam atau promosi';
      case ReportReason.harassment:
        return 'Pelecehan atau ujaran kebencian';
      case ReportReason.inappropriate:
        return 'Konten tidak pantas';
      case ReportReason.spoiler:
        return 'Spoiler tanpa tanda';
      case ReportReason.other:
        return 'Lainnya';
    }
  }
}

class BlockedUser {
  const BlockedUser({required this.uid, required this.username});

  final String uid;
  final String username;
}

/// Moderasi konten: melaporkan review/diskusi/balasan dan memblokir pengguna.
///
/// Struktur data:
/// - `reports/{pelapor}_{idKonten}`  : laporan (hanya bisa ditulis; dibaca
///   admin lewat Firebase Console).
/// - `users/{uid}/blocked/{uidDiblokir}` : daftar blokir milik pengguna.
/// - `users/{uid}/hidden/{idKonten}`     : konten yang sudah dilaporkan dan
///   disembunyikan dari tampilan pelapor.
class ModerationService {
  ModerationService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  User _requireUser() {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Silakan login terlebih dahulu.');
    return user;
  }

  CollectionReference<Map<String, dynamic>> _blocked(String uid) =>
      _db.collection('users').doc(uid).collection('blocked');

  CollectionReference<Map<String, dynamic>> _hidden(String uid) =>
      _db.collection('users').doc(uid).collection('hidden');

  // ---------------------------------------------------------------
  // Blokir
  // ---------------------------------------------------------------

  Stream<List<BlockedUser>> blockedUsers() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(const <BlockedUser>[]);

    return _blocked(uid).snapshots().map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              BlockedUser(
                uid: doc.id,
                username: '${doc.data()['username'] ?? 'Pengguna'}',
              ),
          ],
        );
  }

  Stream<Set<String>> blockedUids() =>
      blockedUsers().map((users) => {for (final user in users) user.uid});

  Future<void> blockUser({
    required String uid,
    required String username,
  }) async {
    final me = _requireUser();
    if (uid == me.uid) {
      throw Exception('Anda tidak dapat memblokir diri sendiri.');
    }

    await _blocked(me.uid).doc(uid).set({
      'uid': uid,
      'username': username,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> unblockUser(String uid) async {
    final me = _requireUser();
    await _blocked(me.uid).doc(uid).delete();
  }

  // ---------------------------------------------------------------
  // Laporan
  // ---------------------------------------------------------------

  /// ID konten yang sudah dilaporkan (disembunyikan dari tampilan pengguna).
  Stream<Set<String>> hiddenIds() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(const <String>{});

    return _hidden(uid).snapshots().map(
          (snapshot) => {for (final doc in snapshot.docs) doc.id},
        );
  }

  /// [targetType]: `review`, `discussion`, atau `reply`.
  /// Setelah laporan terkirim, konten langsung disembunyikan untuk pelapor.
  Future<void> reportContent({
    required String mediaKey,
    required String targetType,
    required String targetId,
    required String targetUid,
    String? discussionId,
    required ReportReason reason,
    String details = '',
  }) async {
    final me = _requireUser();
    if (targetUid == me.uid) {
      throw Exception('Anda tidak dapat melaporkan konten sendiri.');
    }

    final hiddenRef = _hidden(me.uid).doc(targetId);
    if ((await hiddenRef.get()).exists) {
      throw Exception('Anda sudah melaporkan konten ini.');
    }

    // ID dokumen berisi uid pelapor dan id konten, sehingga satu pengguna
    // hanya bisa melaporkan satu konten satu kali.
    await _db.collection('reports').doc('${me.uid}_$targetId').set({
      'reporterUid': me.uid,
      'targetType': targetType,
      'targetId': targetId,
      'targetUid': targetUid,
      'mediaKey': mediaKey,
      'discussionId': ?discussionId,
      'reason': reason.name,
      'details': details.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });

    await hiddenRef.set({
      'targetId': targetId,
      'targetType': targetType,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}