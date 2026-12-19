part of '../home_page.dart';

/// Memuat data home (kategori dan musim ini), status offline, dan menyusun section.
mixin _HomeDataMixin on _HomeBase, _HeroMixin {
  /// Dipanggil saat status internet berubah. Jika sedang menampilkan halaman
  /// offline dan koneksi kembali, data dimuat ulang otomatis. Jika koneksi
  /// putus saat halaman masih kosong, tampilkan halaman offline.
  void _onConnectionChanged(InternetStatus status) {
    if (!mounted || _isLoading) return;
    if (status == InternetStatus.connected) {
      if (_offline || _showingCached) _loadHomeData();
    } else if (_allCategoriesFailed) {
      setState(() => _offline = true);
    }
  }

  Future<List<MediaModel>> _loadCategory(
    String category,
    Future<List<MediaModel>> request,
  ) async {
    try {
      final items = await request;
      _homeErrors[category] = items.isEmpty
          ? 'Belum ada data yang dapat ditampilkan.'
          : null;
      return items;
    } catch (error) {
      _homeErrors[category] = friendlyError(error);
      debugPrint('Gagal memuat $category: $error');
      return [];
    }
  }

  /// Muat daftar musim ini; kegagalan tidak dianggap error (ada cadangan).
  Future<List<MediaModel>> _loadSeason(
    String category,
    Future<List<MediaModel>> request,
  ) async {
    try {
      return await request;
    } catch (error) {
      debugPrint('Gagal memuat $category musim ini: $error');
      return [];
    }
  }

  Future<void> _loadHomeData({bool userInitiated = false}) async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      for (final key in _homeErrors.keys) {
        _homeErrors[key] = null;
      }
    });

    // Cek akses internet. Saat offline, request dilayani dari cache tanpa
    // menunggu timeout; halaman offline hanya tampil bila tidak ada data
    // tersimpan sama sekali.
    final online = await ApiCache.instance.checkOnline();
    if (!mounted) return;
    if (userInitiated) await ApiCache.instance.invalidate();
    _showingCached = false;

    // Daftar musim ini dimuat paralel dengan data utama.
    final season = MediaSeason.current();
    final seasonFuture = Future.wait<List<MediaModel>>([
      _loadSeason(
        'Anime',
        _repository.getAnimeThisSeason(season: season, pages: 1),
      ),
      _loadSeason('J-Drama', _repository.getJDrama(pages: 1, season: season)),
      _loadSeason('K-Drama', _repository.getKDrama(pages: 1, season: season)),
    ]);

    final results = await Future.wait<List<MediaModel>>([
      _loadCategory('Film', _repository.getMovies(page: 1)),
      _loadCategory('Series', _repository.getSeries(page: 1)),
      _loadCategory('Anime', _repository.getAnime(page: 1, perPage: 20)),
      _loadCategory('J-Drama', _repository.getJDrama(pages: 3)),
      _loadCategory('K-Drama', _repository.getKDrama(pages: 3)),
    ]);

    final seasonResults = await seasonFuture;
    if (!mounted) return;
    final allEmpty = results.every((items) => items.isEmpty);

    // Semua gagal: bisa jadi koneksi baru saja putus. Cek ulang sebelum
    // menampilkan error API.
    final lostConnection =
        allEmpty && (!online || !await ApiCache.instance.checkOnline());
    if (!mounted) return;
    _showingCached = !online && !allEmpty;

    setState(() {
      _homeData['Film'] = results[0];
      _homeData['Series'] = results[1];
      _homeData['Anime'] = results[2];
      _homeData['J-Drama'] = results[3];
      _homeData['K-Drama'] = results[4];
      _seasonData['Anime'] = seasonResults[0];
      _seasonData['J-Drama'] = seasonResults[1];
      _seasonData['K-Drama'] = seasonResults[2];
      _isLoading = false;
      _offline = lostConnection;
      _heroItems = _buildHeroItems();
      _heroIndex = 0;
    });
    if (lostConnection && userInitiated) _showStillOfflineMessage();
    if (_showingCached) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Anda sedang offline. Menampilkan data tersimpan.'),
          ),
        );
    }
    if (_heroController.hasClients) _heroController.jumpToPage(0);
    _startHeroTimer();
  }

  void _showStillOfflineMessage() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Masih belum tersambung ke internet.')),
      );
  }

  List<_HomeSection> _buildSections() {
    final movies = _homeData['Film'] ?? [];
    final series = _homeData['Series'] ?? [];
    final anime = _homeData['Anime'] ?? [];
    final jdrama = _homeData['J-Drama'] ?? [];
    final kdrama = _homeData['K-Drama'] ?? [];

    final featured = <MediaModel>[
      ...movies.take(2),
      ...series.take(2),
      ...anime.take(2),
      ...jdrama.take(1),
      ...kdrama.take(1),
    ];
    final seen = <String>{};
    final recommendations = featured
        .where((item) {
          final key = '${item.mediaType}:${item.externalId ?? item.title}'
              .toLowerCase();
          return item.imageUrl.isNotEmpty && seen.add(key);
        })
        .take(8)
        .toList();

    return [
      _HomeSection(
        title: 'Rekomendasi Untukmu',
        featured: true,
        items: recommendations,
        isLoading: _isLoading,
        errorMessage: _allCategoriesFailed
            ? 'Data rekomendasi tidak tersedia karena API gagal.'
            : null,
      ),
      _section(
        'Series Terbaru',
        _newestFirst(series).take(_newestLimit).toList(),
        'Series',
      ),
      _section('Series Unggulan', series.take(15).toList(), 'Series'),
      _section(
        'Film Populer',
        _topRated(movies).take(_popularLimit).toList(),
        'Film',
      ),
      _section(
        'Film Terbaru',
        _newestFirst(movies).take(_newestLimit).toList(),
        'Film',
      ),
      _section('Anime Terpopuler', anime.take(_popularLimit).toList(), 'Anime'),
      _section('Anime Terbaru', _newestThisSeason('Anime'), 'Anime'),
      _section(
        'J-Drama Terpopuler',
        jdrama.take(_popularLimit).toList(),
        'J-Drama',
      ),
      _section('J-Drama Terbaru', _newestThisSeason('J-Drama'), 'J-Drama'),
      _section(
        'K-Drama Terpopuler',
        kdrama.take(_popularLimit).toList(),
        'K-Drama',
      ),
      _section('K-Drama Terbaru', _newestThisSeason('K-Drama'), 'K-Drama'),
    ];
  }

  _HomeSection _section(String title, List<MediaModel> items, String type) {
    return _HomeSection(
      title: title,
      items: items,
      listType: type,
      total: (_homeData[type] ?? []).length,
      isLoading: _isLoading,
      errorMessage: _homeErrors[type],
    );
  }
}
