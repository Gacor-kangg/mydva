import '../models/media_model.dart';
import '../models/media_season.dart';
import 'anime_dedup.dart';
import '../services/anilist_service.dart';
import '../services/api_exception.dart';
import '../services/kitsu_service.dart';
import '../services/tmdb_service.dart';

/// Cara penyedia API mengurutkan daftar media.
enum MediaListMode { popular, topRated, newest }

class MediaRepository {
  final TmdbService _tmdbService;
  final AnilistService _anilistService;
  final KitsuService _kitsuService;

  MediaRepository({
    required TmdbService tmdbService,
    required AnilistService anilistService,
    required KitsuService kitsuService,
  }) : _tmdbService = tmdbService,
       _anilistService = anilistService,
       _kitsuService = kitsuService;

  // =========================
  // FILM - TMDB
  // =========================

  Future<List<MediaModel>> getMovies({
    int page = 1,
  }) {
    return _tmdbService.getPopularMovies(page: page);
  }

  // =========================
  // SERIES - TMDB
  // =========================

  Future<List<MediaModel>> getSeries({
    int page = 1,
  }) {
    return _tmdbService.getPopularSeries(page: page);
  }

  // =========================
  // ANIME - ANILIST + KITSU
  // =========================

  Future<List<MediaModel>> getAnime({
    int page = 1,
    int perPage = 20,
  }) async {
    List<MediaModel> anilistResults = [];
    List<MediaModel> kitsuResults = [];

    ApiException? anilistError;
    ApiException? kitsuError;

    // Ambil data dari AniList.
    try {
      anilistResults = await _anilistService.getTrendingAnime(
        page: page,
        perPage: perPage,
      );
    } on ApiException catch (error) {
      anilistError = error;
    }

    // Ambil data tambahan dari Kitsu.
    try {
      kitsuResults = await _kitsuService.getPopularAnime(
        page: page,
        perPage: perPage,
      );
    } on ApiException catch (error) {
      kitsuError = error;
    }

    // Jika kedua API gagal, tampilkan error.
    if (anilistError != null && kitsuError != null) {
      throw ApiException(
        'AniList dan Kitsu gagal mengambil data. '
        'AniList: ${anilistError.message} '
        'Kitsu: ${kitsuError.message}',
      );
    }

    // AniList diprioritaskan, Kitsu melengkapi katalog.
    return _mergeAnime(
      anilistResults,
      kitsuResults,
    );
  }

  // =========================
  // DAFTAR BERHALAMAN (media list)
  // =========================

  /// Satu halaman daftar media untuk [type], diurutkan oleh penyedia API:
  /// - [MediaListMode.popular]  : urutan popularitas/trending penyedia.
  /// - [MediaListMode.topRated] : rating tertinggi di seluruh katalog penyedia.
  /// - [MediaListMode.newest]   : paling baru. Untuk Anime/J-Drama/K-Drama,
  ///   bila [season] diisi, hanya judul yang tayang pada musim itu.
  /// Halaman dimulai dari 1. Hasil kosong berarti tidak ada halaman lagi.
  Future<List<MediaModel>> getMediaPage(
    String type, {
    required int page,
    MediaListMode mode = MediaListMode.popular,
    MediaSeason? season,
  }) {
    switch (type) {
      case 'Film':
        switch (mode) {
          case MediaListMode.popular:
            return _tmdbService.getPopularMovies(page: page);
          case MediaListMode.topRated:
            return _tmdbService.getTopRatedMovies(page: page);
          case MediaListMode.newest:
            return _tmdbService.getNewestMovies(page: page);
        }

      case 'Series':
        switch (mode) {
          case MediaListMode.popular:
            return _tmdbService.getPopularSeries(page: page);
          case MediaListMode.topRated:
            return _tmdbService.getTopRatedSeries(page: page);
          case MediaListMode.newest:
            return _tmdbService.getNewestSeries(page: page);
        }

      case 'Anime':
        switch (mode) {
          case MediaListMode.popular:
            return getAnime(page: page);
          case MediaListMode.topRated:
            return _anilistService.getTopRatedAnime(page: page);
          case MediaListMode.newest:
            final current = season ?? MediaSeason.current();
            return _anilistService.getSeasonalAnime(
              season: current.anilistName,
              seasonYear: current.year,
              page: page,
            );
        }

      case 'J-Drama':
      case 'K-Drama':
        final isJapan = type == 'J-Drama';
        final String sortBy;
        DateTime? from;
        DateTime? to;
        switch (mode) {
          case MediaListMode.popular:
            sortBy = TmdbService.sortPopular;
          case MediaListMode.topRated:
            sortBy = TmdbService.sortTopRated;
          case MediaListMode.newest:
            sortBy = TmdbService.sortNewest;
            from = season?.start;
            to = season?.end;
        }
        return isJapan
            ? _tmdbService.getJDrama(
                page: page,
                sortBy: sortBy,
                airedFrom: from,
                airedTo: to,
              )
            : _tmdbService.getKDrama(
                page: page,
                sortBy: sortBy,
                airedFrom: from,
                airedTo: to,
              );
    }

    return Future.value(const <MediaModel>[]);
  }

  // =========================
  // MUSIM INI (Anime, J-Drama, K-Drama)
  // =========================

  /// Anime yang tayang pada musim ini, dari AniList (season + seasonYear),
  /// dimuat [pages] halaman (50 judul per halaman), diurutkan dari yang terbaru.
  Future<List<MediaModel>> getAnimeThisSeason({
    MediaSeason? season,
    int pages = 2,
  }) async {
    final current = season ?? MediaSeason.current();
    final results = await Future.wait([
      for (var page = 1; page <= pages; page++)
        _anilistService.getSeasonalAnime(
          season: current.anilistName,
          seasonYear: current.year,
          page: page,
        ),
    ]);

    final seen = <String>{};
    return [
      for (final list in results)
        for (final item in list)
          if (seen.add(item.mediaKey)) item,
    ];
  }

  // =========================
  // J-DRAMA & K-DRAMA - TMDB
  // =========================
  //
  // [pages] = jumlah halaman TMDB (20 judul per halaman) yang diambil
  // sekaligus. [newest] = true untuk urutan tayang terbaru.
  // [season] = hanya judul yang tayang pertama kali pada musim tersebut
  // (otomatis urutan terbaru).

  Future<List<MediaModel>> getJDrama({
    int pages = 3,
    bool newest = false,
    MediaSeason? season,
  }) {
    return _fetchPages(
      pages,
      (page) => _tmdbService.getJDrama(
        page: page,
        sortBy: newest || season != null
            ? TmdbService.sortNewest
            : TmdbService.sortPopular,
        airedFrom: season?.start,
        airedTo: season?.end,
      ),
    );
  }

  Future<List<MediaModel>> getKDrama({
    int pages = 3,
    bool newest = false,
    MediaSeason? season,
  }) {
    return _fetchPages(
      pages,
      (page) => _tmdbService.getKDrama(
        page: page,
        sortBy: newest || season != null
            ? TmdbService.sortNewest
            : TmdbService.sortPopular,
        airedFrom: season?.start,
        airedTo: season?.end,
      ),
    );
  }

  Future<List<MediaModel>> _fetchPages(
    int pages,
    Future<List<MediaModel>> Function(int page) loader,
  ) async {
    final responses = await Future.wait(
      [for (var page = 1; page <= pages; page++) loader(page)],
    );

    final seen = <String>{};
    final result = <MediaModel>[];

    for (final media in responses.expand((list) => list)) {
      final id = media.externalId;
      if (id == null || seen.add(id)) result.add(media);
    }

    return result;
  }

  // =========================
  // SEARCH FILM & SERIES - TMDB
  // =========================

  Future<List<MediaModel>> searchMovies(String keyword) {
    return _tmdbService.searchMovies(keyword);
  }

  Future<List<MediaModel>> searchSeries(String keyword) {
    return _tmdbService.searchSeries(keyword);
  }

  // =========================
  // SEARCH ANIME
  // =========================

  Future<List<MediaModel>> searchAnime(
    String keyword,
  ) async {
    List<MediaModel> anilistResults = [];
    List<MediaModel> kitsuResults = [];

    ApiException? anilistError;
    ApiException? kitsuError;

    // Pencarian AniList akan ditambahkan
    // pada pembaruan AnilistService berikutnya.
    try {
      anilistResults = await _anilistService.searchAnime(keyword);
    } on ApiException catch (error) {
      anilistError = error;
    }

    try {
      kitsuResults = await _kitsuService.searchAnime(keyword);
    } on ApiException catch (error) {
      kitsuError = error;
    }

    if (anilistError != null && kitsuError != null) {
      throw ApiException(
        'Pencarian anime gagal. '
        'AniList: ${anilistError.message} '
        'Kitsu: ${kitsuError.message}',
      );
    }

    return _mergeAnime(
      anilistResults,
      kitsuResults,
    );
  }

  // =========================
  // SEARCH J-DRAMA
  // =========================

  Future<List<MediaModel>> searchJDrama(
    String keyword,
  ) {
    return _tmdbService.searchDrama(
      keyword: keyword,
      countryCode: TmdbService.japanCode,
      mediaType: 'J-Drama',
    );
  }

  // =========================
  // SEARCH K-DRAMA
  // =========================

  Future<List<MediaModel>> searchKDrama(
    String keyword,
  ) {
    return _tmdbService.searchDrama(
      keyword: keyword,
      countryCode: TmdbService.koreaCode,
      mediaType: 'K-Drama',
    );
  }

  // =========================
  // MERGE ANIME
  // =========================

  /// AniList adalah sumber utama. Judul Kitsu yang sama dengan hasil AniList
  /// (cocok lewat semua varian judul) tidak ditampilkan lagi.
  List<MediaModel> _mergeAnime(
    List<MediaModel> anilist,
    List<MediaModel> kitsu,
  ) {
    final index = AnimeDedup.buildIndex(anilist);
    return [
      ...anilist,
      ...kitsu.where((item) => !AnimeDedup.matches(item, index)),
    ];
  }

  // =========================
  // DISPOSE
  // =========================

  void dispose() {
    _tmdbService.dispose();
    _anilistService.dispose();
    _kitsuService.dispose();
  }
}