import 'package:flutter/foundation.dart';
import '../utils/error_message.dart';

import '../models/media_model.dart';
import '../models/media_season.dart';
import '../services/api_cache.dart';
import '../repositories/media_repository.dart';
import '../services/api_exception.dart';
import 'dart:async';

class MediaController extends ChangeNotifier {
  final MediaRepository _repository;

  MediaController({required MediaRepository repository})
    : _repository = repository;

  static const List<String> mediaTypes = [
    'Film',
    'Series',
    'Anime',
    'J-Drama',
    'K-Drama',
  ];

  List<MediaModel> _mediaList = [];

  bool _isLoading = false;
  String? _errorMessage;

  String _selectedType = 'Film';
  String _searchQuery = '';
  String _selectedSort = 'Popular';

  /// True bila daftar yang tampil adalah hasil filter "musim ini".
  bool _listIsSeasonal = false;

  // --- Pagination ---------------------------------------------------------
  int _nextPage = 2;
  bool _hasMore = true;
  bool _isLoadingMore = false;
  String? _loadMoreError;

  /// Cara urut (dari penyedia API) yang dipakai daftar yang sedang tampil.
  MediaListMode _loadedMode = MediaListMode.popular;

  /// True bila gagal memuat karena perangkat tidak punya akses internet.
  bool _isOffline = false;
  bool get isOffline => _isOffline;

  /// Jenis media yang tayang per musim. Sort "Newest" pada jenis ini hanya
  /// menampilkan judul yang tayang pada musim berjalan.
  static const Set<String> seasonalTypes = {'Anime', 'J-Drama', 'K-Drama'};

  int _requestId = 0;
  bool _resultsFromApiSearch = false;
  Timer? _searchDebounce;

  List<MediaModel> get mediaList => List.unmodifiable(_mediaList);

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  String get selectedType => _selectedType;

  String get searchQuery => _searchQuery;

  String get selectedSort => _selectedSort;

  bool get hasError => _errorMessage != null;

  bool get isLoadingMore => _isLoadingMore;
  String? get loadMoreError => _loadMoreError;

  /// True bila masih ada halaman berikutnya. Pencarian tidak dipaginasi.
  bool get hasMore =>
      _hasMore &&
      !hasError &&
      !_resultsFromApiSearch &&
      _searchQuery.isEmpty;

  /// Label musim yang sedang ditampilkan (mis. "Fall 2026"), atau null bila
  /// daftar bukan hasil filter musim.
  String? get seasonLabel =>
      _listIsSeasonal ? MediaSeason.current().label : null;

  /// Mode urut sisi server untuk pilihan sort; null bila diurutkan di aplikasi
  /// (Oldest, A-Z).
  MediaListMode? _serverModeFor(String sort) {
    switch (sort) {
      case 'Popular':
        return MediaListMode.popular;
      case 'Top Rated':
        return MediaListMode.topRated;
      case 'Newest':
        return MediaListMode.newest;
      default:
        return null;
    }
  }

  MediaListMode get _mode =>
      _serverModeFor(_selectedSort) ?? MediaListMode.popular;

  /// Musim berjalan, hanya untuk "Newest" pada jenis yang tayang per musim.
  MediaSeason? get _season =>
      _mode == MediaListMode.newest && seasonalTypes.contains(_selectedType)
          ? MediaSeason.current()
          : null;

  List<MediaModel> get filteredMedia {
    final query = _searchQuery.toLowerCase();

    final skipTitleFilter = _resultsFromApiSearch &&
        (_selectedType == 'Film' || _selectedType == 'Series');

    final result = _mediaList.where((media) {
      return skipTitleFilter || media.title.toLowerCase().contains(query);
    }).toList();

    switch (_selectedSort) {
      case 'A-Z':
        result.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;

      case 'Oldest':
        result.sort(
          (a, b) => (a.releaseYear ?? 0).compareTo(b.releaseYear ?? 0),
        );
        break;

      case 'Newest':
        // Daftar biasa sudah diurutkan penyedia API. Hasil pencarian diurutkan
        // di sini berdasarkan tahun rilis.
        if (_resultsFromApiSearch) {
          result.sort(
            (a, b) => (b.releaseYear ?? 0).compareTo(a.releaseYear ?? 0),
          );
        }
        break;

      case 'Top Rated':
        // Daftar biasa sudah berurutan rating dari penyedia API. Hasil
        // pencarian diurutkan di sini (skala 0-10, tanpa skor di bawah).
        if (_resultsFromApiSearch) {
          result.sort((a, b) {
            final byScore = b.score10.compareTo(a.score10);
            if (byScore != 0) return byScore;
            return (b.voteCount ?? 0).compareTo(a.voteCount ?? 0);
          });
        }
        break;

      case 'Popular':
      default:
        // Ikuti urutan dari penyedia API (popularitas/trending/jumlah
        // pengguna), tidak diurutkan ulang di aplikasi.
        break;
    }

    return result;
  }

  Future<void> loadMedia(String type) async {
    _searchDebounce?.cancel();
    if (!mediaTypes.contains(type)) {
      _errorMessage = 'Jenis media tidak dikenal.';
      _mediaList = [];
      notifyListeners();
      return;
    }

    _selectedType = type;
    _resultsFromApiSearch = false;
    _listIsSeasonal = false;
    _isOffline = false;
    _isLoadingMore = false;
    _loadMoreError = null;
    _nextPage = 2;
    _hasMore = true;
    final mode = _mode;
    final season = _season;
    final seasonal = season != null;

    final currentRequest = ++_requestId;

    _isLoading = true;
    _errorMessage = null;
    _mediaList = [];

    notifyListeners();

    try {
      final result = await _repository.getMediaPage(
        type,
        page: 1,
        mode: mode,
        season: season,
      );

      if (currentRequest != _requestId) return;

      _mediaList = result;
      _listIsSeasonal = seasonal;
      _loadedMode = mode;
      _hasMore = result.isNotEmpty;
      _errorMessage = null;
    } on ApiException catch (error) {
      final online = await ApiCache.instance.checkOnline();
      if (currentRequest != _requestId) return;

      _isOffline = !online;
      _mediaList = [];
      _errorMessage = error.message;
    } catch (error) {
      final online = await ApiCache.instance.checkOnline();
      if (currentRequest != _requestId) return;

      _isOffline = !online;
      _mediaList = [];
      _errorMessage = 'Terjadi kesalahan: ${friendlyError(error)}';
    } finally {
      if (currentRequest == _requestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  
  void setSearchQuery(String query) {
    _searchQuery = query.trim();
    notifyListeners();

    _searchDebounce?.cancel();

    if (_searchQuery.isEmpty) {
      loadMedia(_selectedType);
      return;
    }

    _searchDebounce = Timer(
      const Duration(milliseconds: 500),
      () => _searchMediaFromApi(_searchQuery),
    );
  }

  Future<void> _searchMediaFromApi(String keyword) async {
    final currentRequest = ++_requestId;

    _isLoading = true;
    _errorMessage = null;
    _mediaList = [];
    _listIsSeasonal = false;
    _isOffline = false;
    _isLoadingMore = false;
    _loadMoreError = null;

    notifyListeners();

    try {
      late final List<MediaModel> result;

      switch (_selectedType) {
        case 'Film':
          result = await _repository.searchMovies(keyword);
          break;

        case 'Series':
          result = await _repository.searchSeries(keyword);
          break;

        case 'Anime':
          result = await _repository.searchAnime(keyword);
          break;

        case 'J-Drama':
          result = await _repository.searchJDrama(keyword);
          break;

        case 'K-Drama':
          result = await _repository.searchKDrama(keyword);
          break;

        default:
          result = [];
      }

      if (currentRequest != _requestId) return;

      _mediaList = result;
      _resultsFromApiSearch = true;
    } on ApiException catch (error) {
      final online = await ApiCache.instance.checkOnline();
      if (currentRequest != _requestId) return;

      _isOffline = !online;
      _mediaList = [];
      _errorMessage = error.message;
    } catch (error) {
      final online = await ApiCache.instance.checkOnline();
      if (currentRequest != _requestId) return;

      _isOffline = !online;
      _mediaList = [];
      _errorMessage = 'Terjadi kesalahan saat mencari: ${friendlyError(error)}';
    } finally {
      if (currentRequest == _requestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }


  void setSort(String sort) {
    if (sort == _selectedSort) return;

    _selectedSort = sort;

    // Popular, Top Rated, dan Newest diurutkan oleh penyedia API, jadi daftar
    // dimuat ulang bila mode-nya berbeda dari daftar yang sedang tampil.
    // Oldest dan A-Z diurutkan di aplikasi pada data yang sudah termuat.
    final target = _serverModeFor(sort);
    final needsReload = target != null &&
        target != _loadedMode &&
        _searchQuery.isEmpty &&
        !_resultsFromApiSearch;

    if (needsReload) {
      loadMedia(_selectedType);
      return;
    }
    notifyListeners();
  }

  /// Muat halaman berikutnya (infinite scroll) dan tambahkan ke daftar.
  Future<void> loadMore() async {
    if (_isLoading || _isLoadingMore || !hasMore) return;

    final requestId = _requestId;
    final type = _selectedType;
    final mode = _loadedMode;
    final season = _listIsSeasonal ? MediaSeason.current() : null;
    final page = _nextPage;

    _isLoadingMore = true;
    _loadMoreError = null;
    notifyListeners();

    try {
      final more = await _repository.getMediaPage(
        type,
        page: page,
        mode: mode,
        season: season,
      );
      // Pengguna berpindah jenis/sort selama memuat: abaikan hasil lama.
      if (requestId != _requestId) return;

      final seen = _mediaList.map((media) => media.mediaKey).toSet();
      final fresh = more.where((media) => seen.add(media.mediaKey)).toList();

      _mediaList = [..._mediaList, ...fresh];
      _nextPage = page + 1;
      // Halaman kosong, atau hanya berisi judul yang sudah ada: sudah habis.
      if (fresh.isEmpty) _hasMore = false;
    } catch (error) {
      if (requestId != _requestId) return;
      _loadMoreError = friendlyError(error);
    } finally {
      if (requestId == _requestId) {
        _isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  /// Muat ulang dengan data terbaru dari jaringan (cache dibuang bila online).
  Future<void> refresh() async {
    await ApiCache.instance.invalidate();
    return loadMedia(_selectedType);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _requestId++;
    super.dispose();
  }
}