import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';
import 'package:path_provider/path_provider.dart';

class _CacheEntry {
  _CacheEntry(this.storedAt, this.body, this.raw);

  final DateTime storedAt;

  /// Isi respons sebagai string JSON (atau string apa adanya bila [raw]).
  final String body;
  final bool raw;

  dynamic decode() => raw ? body : jsonDecode(body);
  Duration get age => DateTime.now().difference(storedAt);
}

/// Cache respons API (TMDB, AniList, Kitsu) di memori dan di penyimpanan
/// sementara perangkat.
///
/// - Respons yang masih segar ([freshFor]) langsung dipakai tanpa ke jaringan.
/// - Bila jaringan gagal, kena batas permintaan (429) atau server error (5xx),
///   respons lama (maks. [staleFor]) dipakai sebagai cadangan.
/// - Saat [offline] true, request tidak menyentuh jaringan: dilayani dari cache
///   atau langsung gagal (tanpa menunggu timeout).
class ApiCache {
  ApiCache._();
  static final ApiCache instance = ApiCache._();

  static const Duration freshFor = Duration(minutes: 15);
  static const Duration staleFor = Duration(days: 7);

  static const int _maxMemoryEntries = 40;
  static const int _maxFiles = 80;
  static const int _maxEntryChars = 1500000;

  /// True bila perangkat tidak punya akses internet.
  bool offline = false;

  final LinkedHashMap<String, _CacheEntry> _memory = LinkedHashMap();
  Future<Directory?>? _dirFuture;
  int _writesSinceTrim = 0;
  StreamSubscription<InternetStatus>? _subscription;

  /// Mulai memantau koneksi. Panggil sekali saat aplikasi dibuka.
  void startMonitoring() {
    if (_subscription != null) return;
    checkOnline();
    _subscription = InternetConnection().onStatusChange.listen(
      (status) => offline = status != InternetStatus.connected,
    );
  }

  /// Cek akses internet sebenarnya dan perbarui [offline].
  Future<bool> checkOnline() async {
    try {
      final online = await InternetConnection().hasInternetAccess;
      offline = !online;
      return online;
    } catch (_) {
      return !offline;
    }
  }

  // ---------------------------------------------------------------
  // Penyimpanan
  // ---------------------------------------------------------------

  Future<Directory?> _directory() {
    return _dirFuture ??= () async {
      try {
        final base = await getTemporaryDirectory();
        final dir = Directory('${base.path}/api_cache');
        if (!await dir.exists()) await dir.create(recursive: true);
        return dir;
      } catch (error) {
        debugPrint('Cache disk tidak tersedia: $error');
        return null;
      }
    }();
  }

  Future<_CacheEntry?> _read(String key) async {
    final cached = _memory.remove(key);
    if (cached != null) {
      _memory[key] = cached; // tandai baru dipakai
      return cached;
    }

    final dir = await _directory();
    if (dir == null) return null;

    try {
      final file = File('${dir.path}/$key.json');
      if (!await file.exists()) return null;
      final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final entry = _CacheEntry(
        DateTime.fromMillisecondsSinceEpoch(json['t'] as int),
        json['b'] as String,
        json['raw'] == true,
      );
      _remember(key, entry);
      return entry;
    } catch (_) {
      return null;
    }
  }

  void _remember(String key, _CacheEntry entry) {
    _memory.remove(key);
    _memory[key] = entry;
    while (_memory.length > _maxMemoryEntries) {
      _memory.remove(_memory.keys.first);
    }
  }

  Future<void> write(String key, dynamic data) async {
    final bool raw = data is String;
    final String body;
    try {
      body = raw ? data : jsonEncode(data);
    } catch (_) {
      return; // tidak bisa diserialisasi: lewati
    }
    if (body.length > _maxEntryChars) return;

    final entry = _CacheEntry(DateTime.now(), body, raw);
    _remember(key, entry);

    final dir = await _directory();
    if (dir == null) return;
    try {
      await File('${dir.path}/$key.json').writeAsString(
        jsonEncode({
          't': entry.storedAt.millisecondsSinceEpoch,
          'raw': raw,
          'b': body,
        }),
      );
      if (++_writesSinceTrim >= 20) {
        _writesSinceTrim = 0;
        unawaited(_trim(dir));
      }
    } catch (_) {}
  }

  /// Hapus berkas tertua bila jumlahnya melebihi batas.
  Future<void> _trim(Directory dir) async {
    try {
      final files = <(File, DateTime)>[];
      await for (final entity in dir.list()) {
        if (entity is File) {
          files.add((entity, (await entity.stat()).modified));
        }
      }
      if (files.length <= _maxFiles) return;
      files.sort((a, b) => a.$2.compareTo(b.$2));
      for (final item in files.take(files.length - _maxFiles)) {
        await item.$1.delete();
      }
    } catch (_) {}
  }

  /// Buang semua cache agar data berikutnya diambil ulang dari jaringan.
  /// Tidak melakukan apa-apa saat offline (cache adalah satu-satunya data).
  Future<void> invalidate() async {
    if (offline) return;
    _memory.clear();
    final dir = await _directory();
    if (dir == null) return;
    try {
      await for (final entity in dir.list()) {
        if (entity is File) await entity.delete();
      }
    } catch (_) {}
  }

  // ---------------------------------------------------------------
  // Kunci cache
  // ---------------------------------------------------------------

  /// Kunci stabil dari method + URL + body (untuk GraphQL AniList yang POST).
  static String keyFor(RequestOptions options) {
    var source = '${options.method} ${options.uri}';
    if (options.data != null) {
      try {
        source += ' ${jsonEncode(options.data)}';
      } catch (_) {
        source += ' ${options.data}';
      }
    }
    return _fnv1a(source);
  }

  // FNV-1a 64-bit, hasil hex (aman dipakai sebagai nama berkas).
  static String _fnv1a(String text) {
    final bytes = utf8.encode(text);
    final a = _fnv32(bytes, 0x811c9dc5);
    final b = _fnv32(bytes, 0x9747b28c);
    return a.toRadixString(16).padLeft(8, '0') +
        b.toRadixString(16).padLeft(8, '0');
  }

  static int _fnv32(List<int> bytes, int seed) {
    var hash = seed;
    for (final byte in bytes) {
      hash = _mul32(hash ^ byte, 0x01000193);
    }
    return hash;
  }

  // Perkalian modulo 2^32 yang aman di web (semua hasil antara < 2^53).
  static int _mul32(int a, int b) {
    final ah = (a >> 16) & 0xffff;
    final al = a & 0xffff;
    final bh = (b >> 16) & 0xffff;
    final bl = b & 0xffff;
    final low = al * bl;
    final mid = ((ah * bl + al * bh) & 0xffff) * 0x10000;
    return (low + mid) & 0xffffffff;
  }
}

/// Interceptor Dio yang memakai [ApiCache]. Pasang paling awal agar cadangan
/// cache dipakai segera tanpa menunggu retry.
class CacheInterceptor extends Interceptor {
  CacheInterceptor(this._cache);

  final ApiCache _cache;

  /// Isi `options.extra[skipKey] = true` untuk melewati cache pada request tertentu.
  static const String skipKey = 'skip_cache';
  static const String _keyField = 'cache_key';
  static const String _fromCacheField = 'from_cache';

  bool _cacheable(RequestOptions options) =>
      options.extra[skipKey] != true &&
      (options.method == 'GET' || options.method == 'POST');

  Response<dynamic> _asResponse(RequestOptions options, _CacheEntry entry) {
    return Response<dynamic>(
      requestOptions: options,
      data: entry.decode(),
      statusCode: 200,
      statusMessage: 'OK (cache)',
      extra: {_fromCacheField: true},
    );
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_cacheable(options)) return handler.next(options);

    final key = ApiCache.keyFor(options);
    options.extra[_keyField] = key;

    final entry = await _cache._read(key);
    if (entry != null) {
      final age = entry.age;
      final usable = age <= ApiCache.freshFor ||
          (_cache.offline && age <= ApiCache.staleFor);
      if (usable) return handler.resolve(_asResponse(options, entry));
    }

    if (_cache.offline) {
      // Tidak ada data tersimpan dan tidak ada internet: gagal segera.
      return handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          message: 'Tidak ada koneksi internet.',
        ),
      );
    }

    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    final key = response.requestOptions.extra[_keyField] as String?;
    if (key != null &&
        response.statusCode == 200 &&
        response.extra[_fromCacheField] != true &&
        response.data != null) {
      unawaited(_cache.write(key, response.data));
    }
    handler.next(response);
  }

  bool _canFallBack(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.unknown:
        return true;
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode ?? 0;
        return status == 429 || status >= 500;
      default:
        return false;
    }
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final key = err.requestOptions.extra[_keyField] as String?;
    if (key != null && _canFallBack(err)) {
      final entry = await _cache._read(key);
      if (entry != null && entry.age <= ApiCache.staleFor) {
        return handler.resolve(_asResponse(err.requestOptions, entry));
      }
    }
    handler.next(err);
  }
}