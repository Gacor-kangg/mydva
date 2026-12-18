part of '../login_page.dart';

/// Dinding poster di latar belakang (data dari API dan tampilannya).
mixin _LoginWallMixin on _LoginBase {
  // ============================================================
  // DATA DINDING POSTER DARI API
  // ============================================================

  Future<void> _loadWallPosters() async {
    if (mounted) {
      setState(() {
        _wallLoading = true;
        _wallError = null;
      });
    }

    // Masing-masing sumber ditangani secara terpisah.
    // Jika satu API gagal, poster dari API lain tetap digunakan.
    Future<List<MediaModel>> loadSafely(
      Future<List<MediaModel>> future,
      String source,
    ) async {
      try {
        return await future;
      } catch (error) {
        debugPrint('Gagal mengambil poster $source: $error');
        return [];
      }
    }

    final results = await Future.wait([
      loadSafely(_mediaRepository.getMovies(page: 1), 'TMDB Film'),
      loadSafely(_mediaRepository.getSeries(page: 1), 'TMDB Series'),
      loadSafely(
        _mediaRepository.getAnime(page: 1, perPage: 20),
        'AniList dan Kitsu',
      ),
    ]);

    final movies = results[0];
    final series = results[1];
    final anime = results[2];

    // Hanya menggunakan poster dari URL API.
    final apiMovies = movies
        .where((item) => item.imageUrl.startsWith('http'))
        .toList();

    final apiSeries = series
        .where((item) => item.imageUrl.startsWith('http'))
        .toList();

    final apiAnime = anime
        .where((item) => item.imageUrl.startsWith('http'))
        .toList();

    // Susun poster secara bergantian:
    // Film -> Series -> Anime.
    final mixed = <MediaModel>[];

    final longest = [
      apiMovies.length,
      apiSeries.length,
      apiAnime.length,
    ].reduce((a, b) => a > b ? a : b);

    for (int i = 0; i < longest; i++) {
      if (i < apiMovies.length) {
        mixed.add(apiMovies[i]);
      }

      if (i < apiSeries.length) {
        mixed.add(apiSeries[i]);
      }

      if (i < apiAnime.length) {
        mixed.add(apiAnime[i]);
      }
    }

    // Bagi poster ke tiga kolom.
    final columns = <List<MediaModel>>[[], [], []];

    for (int i = 0; i < mixed.length && i < 60; i++) {
      columns[i % 3].add(mixed[i]);
    }

    if (!mounted) return;

    setState(() {
      _movieCount = apiMovies.length;
      _seriesCount = apiSeries.length;
      _animeCount = apiAnime.length;

      _wallColumns = columns;

      _wallLoading = false;

      if (mixed.isEmpty) {
        _wallError = 'Poster belum dapat dimuat dari API.';
      } else {
        _wallError = null;
      }
    });
  }

  // ============================================================
  // LATAR POSTER (layar sempit)
  // ============================================================

  Widget _buildBackdrop() {
    return Stack(
      children: [
        Positioned.fill(child: _buildPosterWall()),
        Positioned.fill(child: Container(color: const Color(0xE60B0B0C))),
      ],
    );
  }

  // ============================================================
  // DINDING POSTER (3 kolom bergeser pelan)
  // ============================================================

  Widget _buildPosterWall() {
    if (_wallLoading) {
      return const ColoredBox(
        color: Color(0xFF101114),
        child: Center(
          child: CircularProgressIndicator(
            color: Colors.white54,
            strokeWidth: 2,
          ),
        ),
      );
    }

    if (_wallColumns.every((column) => column.isEmpty)) {
      return Container(
        color: const Color(0xFF101114),
        alignment: Alignment.center,
        child: Text(
          _wallError ?? 'Poster tidak tersedia',
          style: const TextStyle(color: Colors.white54, fontSize: 13),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        const pad = 16.0;

        final count = _wallColumns.length;
        final colWidth =
            (constraints.maxWidth - pad * 2 - gap * (count - 1)) / count;
        final itemHeight = colWidth * 1.5;

        return ClipRect(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: pad),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = 0; i < count; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  _buildWallColumn(
                    items: _wallColumns[i],
                    width: colWidth,
                    itemHeight: itemHeight,
                    gap: gap,
                    panelHeight: constraints.maxHeight,
                    up: i.isEven,
                    phase: i * 0.33,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildWallColumn({
    required List<MediaModel> items,
    required double width,
    required double itemHeight,
    required double gap,
    required double panelHeight,
    required bool up,
    required double phase,
  }) {
    final setHeight = items.length * (itemHeight + gap);
    final repeats = (panelHeight / setHeight).ceil() + 1;

    return SizedBox(
      width: width,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _wallController,
          builder: (context, _) {
            final t = (_wallController.value + phase) % 1.0;
            final dy = up ? -t * setHeight : -(1 - t) * setHeight;

            return OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: 0,
              maxHeight: double.infinity,
              child: Transform.translate(
                offset: Offset(0, dy),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (int r = 0; r < repeats; r++)
                      for (final item in items)
                        Padding(
                          padding: EdgeInsets.only(bottom: gap),
                          child: SizedBox(
                            width: width,
                            height: itemHeight,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: PosterImage(
                                media: item,
                                width: width,
                                height: itemHeight,
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
