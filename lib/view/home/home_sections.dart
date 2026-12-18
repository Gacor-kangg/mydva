part of '../home_page.dart';

/// Section daftar media: judul section, daftar horizontal, dan kartu media.
mixin _HomeSectionsMixin on _HomeBase, _HomeDataMixin {
  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _buildSectionTitle(_HomeSection section) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 20,
            decoration: BoxDecoration(
              color: lightBlue,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            section.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Container(height: 1, color: borderColor)),
          if (section.listType != null) ...[
            const SizedBox(width: 4),
            TextButton(
              onPressed: () => _openList(section.listType!),
              child: const Text(
                'Lihat semua',
                style: TextStyle(color: lightBlue, fontSize: 13),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // HORIZONTAL LIST
  // ============================================================

  Widget _buildHorizontalList(_HomeSection section) {
    final items = section.items;
    final hasSeeAll = section.listType != null;

    if (items.isEmpty && section.isLoading) {
      return PosterRowSkeleton(featured: section.featured);
    }

    if (items.isEmpty) {
      return SizedBox(
        height: section.featured ? 170 : 130,
        child: Center(
          child: section.isLoading
              ? const CircularProgressIndicator()
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        section.errorMessage ?? 'Data belum tersedia.',
                        style: const TextStyle(color: mutedText),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(width: 12),
                    TextButton.icon(
                      onPressed: _loadHomeData,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Coba lagi'),
                    ),
                  ],
                ),
        ),
      );
    }

    return SizedBox(
      height: section.featured ? 340 : 262,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        itemCount: items.length + (hasSeeAll ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == items.length) return _buildSeeAllCard(section);
          return _buildMediaCard(items[index], featured: section.featured);
        },
      ),
    );
  }

  Widget _buildSeeAllCard(_HomeSection section) {
    return HoverLift(
      onTap: () => _openList(section.listType!),
      child: Container(
        width: 145,
        margin: const EdgeInsets.only(right: 14),
        decoration: BoxDecoration(
          color: headerColor,
          border: Border.all(color: borderColor),
          borderRadius: BorderRadius.circular(4),
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Lihat semua',
              style: TextStyle(
                color: lightBlue,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${section.total} judul',
              style: const TextStyle(color: mutedText, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // MEDIA CARD
  // ============================================================

  Widget _buildMediaCard(MediaModel item, {bool featured = false}) {
    final subtitle = [
      if (item.genre != null) item.genre!,
      if (item.releaseYear != null) item.releaseYear.toString(),
    ].join('  /  ');

    final cardWidth = featured ? 190.0 : 145.0;
    final posterHeight = featured ? 255.0 : 180.0;

    return HoverLift(
      onTap: () => _openDetail(item),
      child: Container(
        width: cardWidth,
        margin: const EdgeInsets.only(right: 14),
        decoration: BoxDecoration(
          color: cardColor,
          border: Border.all(color: borderColor),
          borderRadius: BorderRadius.circular(4),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              height: posterHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PosterImage(media: item),

                  // Badge tipe (hanya untuk kartu rekomendasi, karena
                  // isinya campuran film / series / anime)
                  if (featured && item.genre != null)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: _TypeChip(label: item.genre!, small: true),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 8, 9, 3),
              child: Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: featured ? 14 : 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (subtitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(9, 0, 9, 8),
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: mutedText, fontSize: 11),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
