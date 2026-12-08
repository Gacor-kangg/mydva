import 'package:flutter/foundation.dart';

import '../models/media_model.dart';
import '../models/media_season.dart';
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

  /// Label musim yang sedang ditampilkan (mis. "Fall 2026"), atau null bila
  /// daftar bukan hasil filter musim.
  String? get seasonLabel =>
      _listIsSeasonal ? MediaSeason.current().label : null;

  bool get _wantsSeasonal =>
      _selectedSort == 'Newest' && seasonalTypes.contains(_selectedType);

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

      case 'Newest':
        // Daftar musim ini sudah diurutkan dari tanggal tayang terbaru oleh API.
        if (!_listIsSeasonal) {
          result.sort(
            (a, b) => (b.releaseYear ?? 0).compareTo(a.releaseYear ?? 0),
          );
        }
        break;

      case 'Oldest':
        result.sort(
          (a, b) => (a.releaseYear ?? 0).compareTo(b.releaseYear ?? 0),
        );
        break;

      case 'Top Rated':
        // Murni berdasarkan skor tertinggi (tanpa memandang popularitas).
        // Skor dinormalisasi ke skala 0-10 karena TMDB 0-10, AniList/Kitsu
        // 0-100. Tanpa skor ditaruh paling bawah; skor sama -> jumlah vote.
        result.sort((a, b) {
          final byScore = b.score10.compareTo(a.score10);
          if (byScore != 0) return byScore;
          return (b.voteCount ?? 0).compareTo(a.voteCount ?? 0);
        });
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
    final seasonal = _wantsSeasonal;

    final currentRequest = ++_requestId;

    _isLoading = true;
    _errorMessage = null;
    _mediaList = [];

    notifyListeners();

    try {
      late final List<MediaModel> result;

      switch (type) {
        case 'Film':
          result = await _repository.getMovies();
          break;

        case 'Series':
          result = await _repository.getSeries();
          break;

        case 'Anime':
          result = seasonal
              ? await _repository.getAnimeThisSeason()
              : await _repository.getAnime();
          break;

        case 'J-Drama':
          result = seasonal
              ? await _repository.getJDrama(season: MediaSeason.current())
              : await _repository.getJDrama();
          break;

        case 'K-Drama':
          result = seasonal
              ? await _repository.getKDrama(season: MediaSeason.current())
              : await _repository.getKDrama();
          break;

        default:
          result = [];
      }

      if (currentRequest != _requestId) return;

      _mediaList = result;
      _listIsSeasonal = seasonal;
      _errorMessage = null;
    } on ApiException catch (error) {
      if (currentRequest != _requestId) return;

      _mediaList = [];
      _errorMessage = error.message;
    } catch (error) {
      if (currentRequest != _requestId) return;

      _mediaList = [];
      _errorMessage = 'Terjadi kesalahan: $error';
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
      if (currentRequest != _requestId) return;

      _mediaList = [];
      _errorMessage = error.message;
    } catch (error) {
      if (currentRequest != _requestId) return;

      _mediaList = [];
      _errorMessage = 'Terjadi kesalahan saat mencari: $error';
    } finally {
      if (currentRequest == _requestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }


  void setSort(String sort) {
    if (sort == _selectedSort) return;

    final wasNewest = _selectedSort == 'Newest';
    _selectedSort = sort;

    // "Newest" pada Anime/J-Drama/K-Drama memuat daftar musim ini dari API,
    // jadi daftar dimuat ulang saat sort masuk atau keluar dari "Newest".
    final affectsSeason = (sort == 'Newest' || wasNewest) &&
        seasonalTypes.contains(_selectedType) &&
        _searchQuery.isEmpty;

    if (affectsSeason) {
      loadMedia(_selectedType);
      return;
    }
    notifyListeners();
  }

  Future<void> refresh() {
    return loadMedia(_selectedType);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _requestId++;
    super.dispose();
  }
}