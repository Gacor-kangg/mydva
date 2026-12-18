import 'package:material_ui/material_ui.dart';
import 'no_internet_view.dart';

import '../controllers/media_controller.dart';
import 'media_detail_page.dart';
import '../models/media_model.dart';
import 'poster_image.dart';
import '../repositories/media_repository.dart';
import '../services/anilist_service.dart';
import '../services/tmdb_service.dart';
import 'skeletons.dart';
import 'ui_effects.dart';
import '../services/kitsu_service.dart';
import '../utils/labels.dart';

class MediaListPage extends StatefulWidget {
  final String initialType;

  const MediaListPage({super.key, this.initialType = 'Film'});

  @override
  State<MediaListPage> createState() => _MediaListPageState();
}

class _MediaListPageState extends State<MediaListPage> {
  late final TmdbService _tmdbService;
  late final AnilistService _anilistService;
  late final MediaRepository _repository;
  late final MediaController _controller;
  late final KitsuService _kitsuService;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();

    // Inisialisasi service API.
    _tmdbService = TmdbService();
    _anilistService = AnilistService();
    _kitsuService = KitsuService();

    // Inisialisasi repository.
    _repository = MediaRepository(
      tmdbService: _tmdbService,
      anilistService: _anilistService,
      kitsuService: _kitsuService,
    );

    // Inisialisasi controller.
    _controller = MediaController(repository: _repository);

    // Mendengarkan perubahan state controller.
    _controller.addListener(_onControllerChanged);

    // Infinite scroll: muat halaman berikutnya mendekati dasar daftar.
    _scrollController.addListener(_onScroll);

    // Memuat kategori awal.
    _controller.loadMedia(widget.initialType);
  }

  void _onControllerChanged() {
    if (mounted) {
      setState(() {});
      // Bila daftar belum cukup panjang untuk di-scroll, muat halaman berikutnya.
      WidgetsBinding.instance.addPostFrameCallback((_) => _fillViewport());
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 600) {
      _controller.loadMore();
    }
  }

  void _fillViewport() {
    if (!mounted || !_scrollController.hasClients) return;
    if (_scrollController.position.maxScrollExtent <= 0) {
      _controller.loadMore();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _scrollController.dispose();
    _controller.dispose();
    _repository.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mediaList = _controller.filteredMedia;

    return Scaffold(
      backgroundColor: const Color(0xFF101010),

      appBar: AppBar(
        backgroundColor: const Color(0xFF202020),
        foregroundColor: Colors.white,
        title: const Text(
          'Daftar Media',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      body: Padding(
        padding: const EdgeInsets.all(18),

        child: Column(
          children: [
            // SEARCH
            TextField(
              style: const TextStyle(color: Colors.white),

              decoration: InputDecoration(
                hintText: 'Cari media...',
                hintStyle: const TextStyle(color: Colors.grey),
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                filled: true,
                fillColor: const Color(0xFF202020),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: BorderSide.none,
                ),
              ),

              onChanged: _controller.setSearchQuery,
            ),

            const SizedBox(height: 14),

            

            // DROPDOWNS
            Row(
              children: [
                // MEDIA TYPE
                Expanded(
                  child: PopupMenuButton<String>(
                    tooltip: 'Jenis Media',
                    color: const Color(0xFF202020),
                    offset: const Offset(0, 48),
                    constraints: const BoxConstraints(
                      minWidth: 150,
                      maxWidth: 250,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: const BorderSide(color: Color(0xFF404040)),
                    ),
                    onSelected: (value) {
                      _controller.loadMedia(value);
                    },
                    itemBuilder: (context) => [
                      for (final type in [
                        'Film',
                        'Series',
                        'Anime',
                        'J-Drama',
                        'K-Drama',
                      ])
                        PopupMenuItem<String>(
                          value: type,
                          child: Row(
                            children: [
                              SizedBox(
                                width: 24,
                                child: _controller.selectedType == type
                                    ? const Icon(
                                        Icons.check,
                                        size: 16,
                                      )
                                    : null,
                              ),
                              Text(
                                type,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    child: _dropdownField(
                      'Jenis Media',
                      _controller.selectedType,
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // SORT
                Expanded(
                  child: PopupMenuButton<String>(
                    tooltip: 'Urutkan',
                    color: const Color(0xFF202020),
                    offset: const Offset(0, 48),
                    constraints: const BoxConstraints(
                      minWidth: 150,
                      maxWidth: 250,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: const BorderSide(color: Color(0xFF404040)),
                    ),
                    onSelected: (value) {
                      _controller.setSort(value);
                    },
                    itemBuilder: (context) => [
                      for (final sort in [
                        'Popular',
                        'Top Rated',
                        'Newest',
                        'Oldest',
                        'A-Z',
                      ])
                        PopupMenuItem<String>(
                          value: sort,
                          child: Row(
                            children: [
                              SizedBox(
                                width: 24,
                                child: _controller.selectedSort == sort
                                    ? const Icon(
                                        Icons.check,
                                        size: 16,
                                      )
                                    : null,
                              ),
                              Text(
                                Labels.sort(sort),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    child: _dropdownField(
                      'Urutkan',
                      Labels.sort(_controller.selectedSort),
                    ),
                  ),
                ),
              ],
            ),

            if (_controller.seasonLabel != null) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    size: 16,
                    color: Color(0xFF9DBEFF),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Tayang musim ini · ${_controller.seasonLabel}',
                    style: const TextStyle(
                      color: Color(0xFF9DBEFF),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 20),

            // MEDIA LIST
            Expanded(child: _buildMediaContent(mediaList)),


          ],
        ),
      ),
    );
  }

  // ============================================================
  // MEDIA CONTENT
  // ============================================================

  Widget _buildMediaContent(List<MediaModel> mediaList) {
    // LOADING
    if (_controller.isLoading) {
      return const MediaListSkeleton();
    }

    // ERROR
    if (_controller.hasError) {
      // Tidak ada internet: satu halaman penuh, bukan pesan error teknis.
      if (_controller.isOffline) {
        return NoInternetView(onRetry: () => _controller.refresh());
      }

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),

          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, color: Colors.redAccent, size: 48),

              const SizedBox(height: 14),

              const Text(
                'Gagal Memuat Data',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                _controller.errorMessage ?? 'Terjadi kesalahan.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),

              const SizedBox(height: 18),

              ElevatedButton.icon(
                onPressed: _controller.refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    // EMPTY DATA
    if (mediaList.isEmpty) {
      return const Center(
        child: Text(
          'Media tidak ditemukan.',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    // SUCCESS
    return RefreshIndicator(
      onRefresh: _controller.refresh,
      color: const Color(0xFF9DBEFF),

      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        // +1 untuk footer (loading / error / akhir daftar).
        itemCount: mediaList.length + 1,

        itemBuilder: (context, index) {
          if (index == mediaList.length) return _buildListFooter(mediaList);

          final media = mediaList[index];

          return _mediaListItem(media);
        },
      ),
    );
  }

  // ============================================================
  // FOOTER (infinite scroll)
  // ============================================================

  Widget _buildListFooter(List<MediaModel> mediaList) {
    if (_controller.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
        ),
      );
    }

    if (_controller.loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Text(
              _controller.loadMoreError!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            TextButton.icon(
              onPressed: _controller.loadMore,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      );
    }

    // Seluruh daftar sudah tampil (bukan hasil pencarian).
    if (!_controller.hasMore &&
        mediaList.isNotEmpty &&
        _controller.searchQuery.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: Text(
            'Semua judul sudah ditampilkan.',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ),
      );
    }

    return const SizedBox(height: 24);
  }

  // ============================================================
  // MEDIA LIST ITEM
  // ============================================================

  Widget _mediaListItem(MediaModel media) {
    return HoverLift(
      hoverScale: 1.01,

      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MediaDetailPage(media: media),
          ),
        );
      },

      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),

        decoration: BoxDecoration(
          color: const Color(0xFF202020),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: const Color(0xFF303030)),
        ),

        child: Row(
          children: [
            // POSTER
            ClipRRect(
              borderRadius: BorderRadius.circular(4),

              child: PosterImage(
                media: media,
                width: 65,
                height: 90,
                placeholderColor: Colors.grey.shade800,
                textColor: Colors.grey,
                textSize: 24,
              ),
            ),

            const SizedBox(width: 14),

            // INFORMATION
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    media.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 7),

                  Text(
                    '${media.genre ?? _controller.selectedType} '
                    '• ${media.releaseYear ?? '-'}',
                    style: const TextStyle(color: Colors.grey, fontSize: 14),
                  ),

                  if (media.rating != null) ...[
                    const SizedBox(height: 5),

                    Row(
                      children: [
                        const Icon(Icons.star, color: Colors.amber, size: 16),

                        const SizedBox(width: 4),

                        Text(
                          '${media.formattedRating} '
                          '· ${media.ratingSource ?? ''}',
                          style: const TextStyle(
                            color: Colors.amber,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dropdownField(String label, String value) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF202020),
          border: Border.all(color: const Color(0xFF777777)),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_drop_down,
              color: Colors.grey,
            ),
          ],
        ),
      );
    }
}