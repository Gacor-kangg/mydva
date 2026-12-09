import 'package:dio/dio.dart';

import '../config/api_config.dart';
import '../models/media_model.dart';
import 'api_client.dart';
import 'api_exception.dart';

class TmdbService {
  final Dio _dio;

  TmdbService({Dio? dio})
    : _dio =
          dio ??
          ApiClient.create(
            baseUrl: ApiConfig.tmdbBaseUrl,
            headers: {
              'Authorization': 'Bearer ${ApiConfig.tmdbAccessToken}',
              'accept': 'application/json',
            },
            queryParameters: {'language': ApiConfig.language},
          );

  // Pilihan pengurutan untuk drama (endpoint /discover/tv).
  static const String sortPopular = 'popularity.desc';
  static const String sortNewest = 'first_air_date.desc';
  static const String sortTopRated = 'vote_average.desc';

  static const String japanCode = 'JP';
  static const String koreaCode = 'KR';

  // ID genre TMDB.
  static const String _genreDrama = '18';
  static const String _genreAnimation = '16';

  Future<List<MediaModel>> getPopularMovies({int page = 1}) {
    return _getList(
      endpoint: '/movie/popular',
      mediaType: 'Film',
      parameters: {'page': page.toString()},
    );
  }

  Future<List<MediaModel>> getPopularSeries({int page = 1}) {
    return _getList(
      endpoint: '/tv/popular',
      mediaType: 'Series',
      parameters: {'page': page.toString()},
    );
  }

  /// Film dengan rating tertinggi (urutan dari TMDB, sudah dengan batas vote minimum).
  Future<List<MediaModel>> getTopRatedMovies({int page = 1}) {
    return _getList(
      endpoint: '/movie/top_rated',
      mediaType: 'Film',
      parameters: {'page': page.toString()},
    );
  }

  Future<List<MediaModel>> getTopRatedSeries({int page = 1}) {
    return _getList(
      endpoint: '/tv/top_rated',
      mediaType: 'Series',
      parameters: {'page': page.toString()},
    );
  }

  /// Film yang paling baru dirilis (sampai hari ini), dengan sedikit vote
  /// minimum agar bukan judul kosong.
  Future<List<MediaModel>> getNewestMovies({int page = 1}) {
    return _getList(
      endpoint: '/discover/movie',
      mediaType: 'Film',
      onlyWithPoster: true,
      parameters: {
        'page': page.toString(),
        'sort_by': 'primary_release_date.desc',
        'primary_release_date.lte': _today(),
        'vote_count.gte': '10',
        'include_adult': 'false',
      },
    );
  }

  Future<List<MediaModel>> getNewestSeries({int page = 1}) {
    return _getList(
      endpoint: '/discover/tv',
      mediaType: 'Series',
      onlyWithPoster: true,
      parameters: {
        'page': page.toString(),
        'sort_by': sortNewest,
        'first_air_date.lte': _today(),
        'include_null_first_air_dates': 'false',
        'vote_count.gte': '5',
        'include_adult': 'false',
      },
    );
  }

  static String _today() => DateTime.now().toIso8601String().substring(0, 10);

  Future<List<MediaModel>> searchMovies(String keyword, {int page = 1}) {
    return _searchByKeyword(
      endpoint: '/search/movie',
      mediaType: 'Film',
      keyword: keyword,
      page: page,
    );
  }

  Future<List<MediaModel>> searchSeries(String keyword, {int page = 1}) {
    return _searchByKeyword(
      endpoint: '/search/tv',
      mediaType: 'Series',
      keyword: keyword,
      page: page,
    );
  }

  Future<List<MediaModel>> _searchByKeyword({
    required String endpoint,
    required String mediaType,
    required String keyword,
    required int page,
  }) async {
    final query = keyword.trim();
    if (query.isEmpty) return [];

    return _getList(
      endpoint: endpoint,
      mediaType: mediaType,
      parameters: {'query': query, 'page': page.toString()},
      onlyWithPoster: true,
    );
  }

  // =========================
  // J-DRAMA & K-DRAMA
  // =========================

  /// [airedFrom]/[airedTo]: batasi tanggal tayang pertama (untuk "musim ini").
  Future<List<MediaModel>> getJDrama({
    int page = 1,
    String sortBy = sortPopular,
    DateTime? airedFrom,
    DateTime? airedTo,
  }) {
    return _discoverDrama(
      countryCode: japanCode,
      language: 'ja',
      mediaType: 'J-Drama',
      page: page,
      sortBy: sortBy,
      excludeAnimation: true, // anime sudah punya kategori sendiri
      airedFrom: airedFrom,
      airedTo: airedTo,
    );
  }

  Future<List<MediaModel>> getKDrama({
    int page = 1,
    String sortBy = sortPopular,
    DateTime? airedFrom,
    DateTime? airedTo,
  }) {
    return _discoverDrama(
      countryCode: koreaCode,
      language: 'ko',
      mediaType: 'K-Drama',
      page: page,
      sortBy: sortBy,
      excludeAnimation: true,
      airedFrom: airedFrom,
      airedTo: airedTo,
    );
  }

  Future<List<MediaModel>> searchDrama({
    required String keyword,
    required String countryCode,
    required String mediaType,
  }) async {
    final query = keyword.trim();
    if (query.isEmpty) return [];

    final results = await _getList(
      endpoint: '/search/tv',
      mediaType: mediaType,
      parameters: {'query': query, 'page': '1'},
      onlyWithPoster: true,
      rawFilter: (item) {
        final origin = item['origin_country'];
        final genreIds = item['genre_ids'];

        final matchesCountry = origin is List &&
            origin.map((e) => e.toString().toUpperCase()).contains(countryCode);

        final isAnimation =
            genreIds is List && genreIds.contains(int.parse(_genreAnimation));

        return matchesCountry && !isAnimation;
      },
    );

    return results;
  }

  Future<List<MediaModel>> _discoverDrama({
    required String countryCode,
    required String language,
    required String mediaType,
    required int page,
    required String sortBy,
    required bool excludeAnimation,
    DateTime? airedFrom,
    DateTime? airedTo,
  }) {
    final isNewest = sortBy == sortNewest;
    final now = DateTime.now();
    // Batas akhir tidak boleh melewati hari ini (hanya yang sudah tayang).
    final upperBound = airedTo != null && airedTo.isBefore(now) ? airedTo : now;
    final today = upperBound.toIso8601String().substring(0, 10);

    return _getList(
      endpoint: '/discover/tv',
      mediaType: mediaType,
      onlyWithPoster: true,
      parameters: {
        'page': page.toString(),
        'sort_by': sortBy,
        'with_origin_country': countryCode,
        'with_original_language': language,
        'with_genres': _genreDrama,
        if (excludeAnimation) 'without_genres': _genreAnimation,
        'include_null_first_air_dates': 'false',
        // Untuk "terbaru": hanya yang sudah tayang dan punya sedikit suara,
        // supaya bukan judul kosong/tidak dikenal.
        if (airedFrom != null)
          'first_air_date.gte': airedFrom.toIso8601String().substring(0, 10),
        if (isNewest) 'first_air_date.lte': today,
        if (isNewest) 'vote_count.gte': '3',
        // Rating tertinggi: butuh minimal vote agar bukan judul dengan 1-2 suara.
        if (sortBy == sortTopRated) 'vote_count.gte': '50',
      },
    );
  }

  // =========================
  // HTTP
  // =========================

  Future<List<MediaModel>> _getList({
    required String endpoint,
    required String mediaType,
    required Map<String, String> parameters,
    bool onlyWithPoster = false,
    bool Function(Map<String, dynamic> item)? rawFilter,
  }) async {
    if (ApiConfig.tmdbAccessToken.isEmpty) {
      throw const ApiException('TMDB Access Token belum dikonfigurasi.');
    }

    try {
      final response = await _dio.get<dynamic>(
        endpoint,
        queryParameters: parameters,
      );

      final decoded = ApiClient.asJsonMap(response.data, source: 'TMDB');

      final results = decoded['results'];

      if (results is! List) {
        throw const ApiException(
          'Data media tidak ditemukan pada respons TMDB.',
        );
      }

      return results
          .whereType<Map<String, dynamic>>()
          .where((item) => rawFilter == null || rawFilter(item))
          .map((item) => MediaModel.fromTmdb(item, mediaType: mediaType))
          .where((media) => !onlyWithPoster || media.imageUrl.isNotEmpty)
          .toList();
    } on ApiException {
      rethrow;
    } on DioException catch (error) {
      throw ApiException.fromDio(error, source: 'TMDB');
    } catch (error) {
      throw ApiException('Gagal memproses data TMDB: $error');
    }
  }

  void dispose() {
    _dio.close();
  }
}