part of '../home_page.dart';

/// Slider hero di bagian atas home.
mixin _HeroMixin on _HomeBase {
  List<MediaModel> _buildHeroItems() {
    final candidates = <MediaModel>[
      ..._newestFirst(_homeData['Film'] ?? []),
      ..._newestFirst(_homeData['Series'] ?? []),
      ..._newestFirst(_homeData['Anime'] ?? []),
      ..._newestFirst(_homeData['J-Drama'] ?? []),
      ..._newestFirst(_homeData['K-Drama'] ?? []),
    ];
    final seen = <String>{};
    final result = <MediaModel>[];
    for (final item in candidates) {
      if (item.imageUrl.isEmpty) continue;
      final key = '${item.mediaType}:${item.externalId ?? item.title}'
          .toLowerCase();
      if (!seen.add(key)) continue;
      result.add(item);
      if (result.length >= _heroCount) break;
    }
    return result;
  }

  void _startHeroTimer() {
    _heroTimer?.cancel();
    if (_heroItems.length < 2) return;
    _heroTimer = Timer.periodic(_heroInterval, (_) {
      if (!mounted || !_heroController.hasClients) return;
      _goToHero((_heroIndex + 1) % _heroItems.length, restartTimer: false);
    });
  }

  void _goToHero(int index, {bool restartTimer = true}) {
    if (!_heroController.hasClients) return;
    _heroController.animateToPage(
      index,
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeInOutCubic,
    );
    if (restartTimer) _startHeroTimer();
  }

  // HERO
  // ============================================================

  Widget _buildHero() {
    final wide = MediaQuery.of(context).size.width >= 720;
    final contentHeight = wide ? 360.0 : 320.0;
    final totalHeight = _headerTotal() + contentHeight;

    return SizedBox(
      height: totalHeight,
      width: double.infinity,
      child: Stack(
        children: [
          PageView.builder(
            controller: _heroController,
            itemCount: _heroItems.length,
            onPageChanged: (i) => setState(() => _heroIndex = i),
            itemBuilder: (context, index) =>
                _buildHeroSlide(_heroItems[index], wide),
          ),

          // Tombol panah (hanya di layar lebar)
          if (wide && _heroItems.length > 1) ...[
            Positioned(
              left: 14,
              top: _headerTotal() + (contentHeight - 44) / 2,
              child: _HeroArrow(
                icon: Icons.chevron_left_rounded,
                onTap: () => _goToHero(
                  (_heroIndex - 1 + _heroItems.length) % _heroItems.length,
                ),
              ),
            ),
            Positioned(
              right: 14,
              top: _headerTotal() + (contentHeight - 44) / 2,
              child: _HeroArrow(
                icon: Icons.chevron_right_rounded,
                onTap: () => _goToHero((_heroIndex + 1) % _heroItems.length),
              ),
            ),
          ],

          // Indikator titik
          if (_heroItems.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (int i = 0; i < _heroItems.length; i++)
                    GestureDetector(
                      onTap: () => _goToHero(i),
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut,
                            width: i == _heroIndex ? 22 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: i == _heroIndex
                                  ? lightBlue
                                  : const Color(0x55FFFFFF),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeroSlide(MediaModel item, bool wide) {
    final posterW = wide ? 190.0 : 108.0;
    final posterH = wide ? 285.0 : 162.0;

    final meta = [
      if (item.releaseYear != null) item.releaseYear.toString(),
      if (item.rating != null) item.formattedRating,
    ].join('  /  ');

    final overview = _cleanOverview(item.overview);
    final type = item.genre ?? '';

    final poster = HoverLift(
      hoverScale: 1.02,
      radius: 6,
      onTap: () => _openDetail(item),
      child: Container(
        width: posterW,
        height: posterH,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0x33FFFFFF)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x99000000),
              blurRadius: 28,
              offset: Offset(0, 14),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: PosterImage(media: item, width: posterW, height: posterH),
      ),
    );

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (type.isNotEmpty) _TypeChip(label: type),
        if (type.isNotEmpty) SizedBox(height: wide ? 14 : 10),
        Text(
          item.title,
          maxLines: wide ? 2 : 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white,
            fontSize: wide ? 38 : 22,
            fontWeight: FontWeight.w800,
            height: 1.1,
          ),
        ),
        if (meta.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            meta,
            style: const TextStyle(color: AppColors.softText, fontSize: 14),
          ),
        ],
        if (wide && overview.isNotEmpty) ...[
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Text(
              overview,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.softText,
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ),
        ],
        SizedBox(height: wide ? 20 : 14),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            _HeroButton(
              label: 'Lihat detail',
              filled: true,
              onTap: () => _openDetail(item),
            ),
            if (type.isNotEmpty)
              _HeroButton(
                label: 'Semua $type',
                filled: false,
                onTap: () => _openList(type),
              ),
          ],
        ),
      ],
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        // Latar: poster yang diburamkan
        ClipRect(
          child: Transform.scale(
            scale: 1.2,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: PosterImage(
                media: item,
                width: double.infinity,
                height: double.infinity,
              ),
            ),
          ),
        ),

        // Gelapkan dari kiri (supaya teks terbaca)
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xEE0B0B0C), Color(0x990B0B0C)],
            ),
          ),
        ),

        // Menyatu ke warna latar halaman di bagian bawah
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.center,
              end: Alignment.bottomCenter,
              colors: [Color(0x000B0B0C), backgroundColor],
            ),
          ),
        ),

        // Isi
        Padding(
          padding: EdgeInsets.fromLTRB(
            wide ? 64 : 18,
            _headerTotal() + (wide ? 24 : 14),
            wide ? 64 : 18,
            wide ? 36 : 34,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1300),
              child: wide
                  ? Row(
                      children: [
                        Expanded(child: text),
                        const SizedBox(width: 40),
                        poster,
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        poster,
                        const SizedBox(width: 16),
                        Expanded(child: text),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
