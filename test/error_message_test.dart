import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterproject/services/api_exception.dart';
import 'package:flutterproject/utils/error_message.dart';

void main() {
  group('friendlyError', () {
    test('ApiException: hanya pesan, tanpa awalan nama kelas', () {
      const error = ApiException('Tidak dapat terhubung ke TMDB.');
      expect(friendlyError(error), 'Tidak dapat terhubung ke TMDB.');
      expect(error.toString(), 'Tidak dapat terhubung ke TMDB.');
    });

    test('Exception buatan sendiri: awalan dibuang, pesan dipertahankan', () {
      expect(
        friendlyError(Exception('Ukuran foto maksimal 5 MB.')),
        'Ukuran foto maksimal 5 MB.',
      );
    });

    test('ArgumentError: pesan validasi dipertahankan', () {
      expect(
        friendlyError(ArgumentError('Alamat email tidak valid.')),
        'Alamat email tidak valid.',
      );
    });

    test('FirebaseException: izin ditolak', () {
      final error = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      );
      expect(friendlyError(error), contains('izin'));
    });

    test('FirebaseException: layanan tidak tersedia', () {
      final error = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
      );
      expect(friendlyError(error), contains('internet'));
    });

    test('FirebaseException: indeks belum dibuat', () {
      final error = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'failed-precondition',
      );
      expect(friendlyError(error), contains('indeks'));
    });

    test('FirebaseException: kode lain tidak membocorkan kode teknis', () {
      final error = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'aborted',
        message: 'detail teknis',
      );
      expect(friendlyError(error), isNot(contains('detail teknis')));
      expect(friendlyError(error), isNot(contains('aborted')));
    });

    test('FirebaseAuthException: jaringan dan terlalu banyak percobaan', () {
      expect(
        friendlyError(FirebaseAuthException(code: 'network-request-failed')),
        contains('Koneksi'),
      );
      expect(
        friendlyError(FirebaseAuthException(code: 'too-many-requests')),
        contains('Terlalu banyak'),
      );
    });

    test('FirebaseAuthException: kode lain memakai pesan bawaannya', () {
      expect(
        friendlyError(
          FirebaseAuthException(code: 'x', message: 'Pesan dari Firebase.'),
        ),
        'Pesan dari Firebase.',
      );
    });

    test('DioException connectionError', () {
      final error = DioException(
        requestOptions: RequestOptions(path: '/'),
        type: DioExceptionType.connectionError,
      );
      expect(friendlyError(error), contains('Tidak dapat terhubung'));
    });

    test('TimeoutException', () {
      expect(friendlyError(TimeoutException('x')), contains('terlalu lama'));
    });

    test('SocketException dianggap masalah koneksi', () {
      expect(
        friendlyError(const SocketException('Failed host lookup')),
        contains('Koneksi bermasalah'),
      );
    });

    test('error tak dikenal memberi pesan umum, bukan detail teknis', () {
      const generic = 'Terjadi kesalahan. Silakan coba lagi.';
      expect(friendlyError(StateError('rahasia teknis')), generic);
      expect(friendlyError(const FormatException('x')), generic);
      expect(friendlyError(null), generic);
    });
  });
}
