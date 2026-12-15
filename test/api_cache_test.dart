import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterproject/services/api_cache.dart';

/// Adapter palsu: menghitung pemanggilan jaringan tanpa koneksi sungguhan.
class _FakeAdapter implements HttpClientAdapter {
  int calls = 0;
  bool fail = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    if (fail) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    return ResponseBody.fromString(
      '{"ok":true,"n":$calls}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeAdapter adapter;
  late Dio dio;

  setUp(() async {
    ApiCache.instance.offline = false;
    await ApiCache.instance.invalidate();

    adapter = _FakeAdapter();
    dio = Dio()..httpClientAdapter = adapter;
    dio.interceptors.add(CacheInterceptor(ApiCache.instance));
  });

  tearDown(() {
    ApiCache.instance.offline = false;
  });

  group('ApiCache.keyFor', () {
    test('request yang sama menghasilkan kunci yang sama', () {
      final a = RequestOptions(path: 'https://a.test/x', method: 'GET');
      final b = RequestOptions(path: 'https://a.test/x', method: 'GET');
      expect(ApiCache.keyFor(a), ApiCache.keyFor(b));
    });

    test('query berbeda menghasilkan kunci berbeda', () {
      final a = RequestOptions(
        path: 'https://a.test/x',
        queryParameters: {'page': 1},
      );
      final b = RequestOptions(
        path: 'https://a.test/x',
        queryParameters: {'page': 2},
      );
      expect(ApiCache.keyFor(a), isNot(ApiCache.keyFor(b)));
    });

    test('body POST ikut menentukan kunci (GraphQL AniList)', () {
      final a = RequestOptions(
        path: 'https://a.test/graphql',
        method: 'POST',
        data: {'query': 'q1'},
      );
      final b = RequestOptions(
        path: 'https://a.test/graphql',
        method: 'POST',
        data: {'query': 'q2'},
      );
      expect(ApiCache.keyFor(a), isNot(ApiCache.keyFor(b)));
    });

    test('kunci aman dipakai sebagai nama berkas', () {
      final key = ApiCache.keyFor(RequestOptions(path: 'https://a.test/x?y=1'));
      expect(key, matches(RegExp(r'^[a-z0-9]+$')));
    });
  });

  group('CacheInterceptor', () {
    test('permintaan kedua yang sama dilayani dari cache', () async {
      final first = await dio.get<dynamic>('https://cache.test/a');
      final second = await dio.get<dynamic>('https://cache.test/a');

      expect(adapter.calls, 1);
      expect(first.data['n'], 1);
      expect(second.data['n'], 1); // data sama persis dari cache
    });

    test('URL berbeda tidak berbagi cache', () async {
      await dio.get<dynamic>('https://cache.test/b1');
      await dio.get<dynamic>('https://cache.test/b2');
      expect(adapter.calls, 2);
    });

    test('skipKey melewati cache', () async {
      final options = Options(extra: {CacheInterceptor.skipKey: true});
      await dio.get<dynamic>('https://cache.test/c', options: options);
      await dio.get<dynamic>('https://cache.test/c', options: options);
      expect(adapter.calls, 2);
    });

    test('POST dengan body sama dilayani dari cache', () async {
      await dio.post<dynamic>('https://cache.test/graphql', data: {'q': 1});
      await dio.post<dynamic>('https://cache.test/graphql', data: {'q': 1});
      await dio.post<dynamic>('https://cache.test/graphql', data: {'q': 2});
      expect(adapter.calls, 2);
    });

    test('offline: data yang sudah tersimpan tetap dilayani', () async {
      await dio.get<dynamic>('https://cache.test/d');
      ApiCache.instance.offline = true;

      final response = await dio.get<dynamic>('https://cache.test/d');

      expect(adapter.calls, 1);
      expect(response.data['ok'], true);
    });

    test('offline tanpa cache: gagal segera tanpa menyentuh jaringan', () async {
      ApiCache.instance.offline = true;

      await expectLater(
        dio.get<dynamic>('https://cache.test/belum-ada'),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.connectionError,
          ),
        ),
      );
      expect(adapter.calls, 0);
    });

    test('kegagalan jaringan tanpa cache tetap berupa error', () async {
      adapter.fail = true;

      await expectLater(
        dio.get<dynamic>('https://cache.test/e'),
        throwsA(isA<DioException>()),
      );
    });
  });
}
