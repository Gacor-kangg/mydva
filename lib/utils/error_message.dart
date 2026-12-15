import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/api_exception.dart';

/// Mengubah error apa pun menjadi pesan yang ramah untuk pengguna
/// (tanpa nama kelas/stack seperti "ApiException:" atau "[cloud_firestore/...]").
String friendlyError(Object? error) {
  if (error is ApiException) return error.message;

  // FirebaseAuthException turunan FirebaseException, jadi cek lebih dulu.
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'network-request-failed':
        return 'Koneksi bermasalah. Periksa internet Anda lalu coba lagi.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.';
      case 'requires-recent-login':
      case 'user-token-expired':
        return 'Sesi Anda berakhir. Silakan login ulang.';
      default:
        return error.message ?? 'Terjadi kesalahan autentikasi.';
    }
  }

  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return 'Anda tidak memiliki izin untuk melakukan ini.';
      case 'unavailable':
      case 'deadline-exceeded':
        return 'Layanan tidak dapat dijangkau. Periksa internet Anda lalu coba lagi.';
      case 'not-found':
        return 'Data tidak ditemukan.';
      case 'unauthenticated':
        return 'Silakan login terlebih dahulu.';
      case 'failed-precondition':
        return 'Konfigurasi database belum lengkap (indeks Firestore belum dibuat). Hubungi pengembang aplikasi.';
      default:
        return 'Terjadi kesalahan pada server. Silakan coba lagi.';
    }
  }

  if (error is DioException) {
    return ApiException.fromDio(error, source: 'server').message;
  }

  if (error is TimeoutException) {
    return 'Koneksi terlalu lama. Silakan coba lagi.';
  }

  // Pesan validasi buatan sendiri, mis. ArgumentError('Alamat email tidak valid.').
  if (error is ArgumentError && error.message != null) {
    return error.message.toString();
  }

  final text = error.toString();

  // Pesan buatan sendiri: throw Exception('Ukuran foto maksimal 5 MB.').
  // Awalan "Exception: " dibuang dan isinya ditampilkan apa adanya.
  if (error is Exception && text.startsWith('Exception: ')) {
    final message = text.substring('Exception: '.length).trim();
    if (message.isNotEmpty) return message;
  }

  if (text.contains('SocketException') || text.contains('Failed host lookup')) {
    return 'Koneksi bermasalah. Periksa internet Anda lalu coba lagi.';
  }

  return 'Terjadi kesalahan. Silakan coba lagi.';
}