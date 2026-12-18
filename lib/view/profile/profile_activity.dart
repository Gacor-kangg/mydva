part of '../profile_page.dart';

/// Aktivitas terbaru My List.
mixin _ProfileActivityMixin on _ProfileBase {
  // ============================================================
  // RECENT ACTIVITY
  // ============================================================

  Widget _buildRecentActivity(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Aktivitas Terbaru',
          'Riwayat',
          onTap: () => _openMyListHistory(context),
        ),
        const SizedBox(height: 10),
        if (_entries.where((entry) => entry.score != null).isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Text(
              'Belum ada rating yang diberikan.',
              style: TextStyle(color: mutedText),
            ),
          )
        else
          ...((_entries.where((entry) => entry.score != null).toList()..sort(
                (a, b) =>
                    (b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                        .compareTo(
                          a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
                        ),
              ))
              .take(3)
              .map(
                (entry) => _activityItem(
                  context: context,
                  entry: entry,
                  title: entry.title,
                  type: _normalizeType(entry.mediaType),
                  status: entry.status,
                  score: entry.score!.toString(),
                  date: entry.updatedAt == null
                      ? 'Tanggal tidak tersedia'
                      : '${entry.updatedAt!.day} ${_month(entry.updatedAt!.month)} ${entry.updatedAt!.year}',
                ),
              )),
      ],
    );
  }

  Widget _poster(String title, String imageUrl) {
    const double w = 58;
    const double h = 82;

    Widget initial() => Container(
      width: w,
      height: h,
      color: const Color(0xFF26262A),
      alignment: Alignment.center,
      child: Text(
        title.isEmpty ? '?' : title[0].toUpperCase(),
        style: const TextStyle(
          color: mutedText,
          fontSize: 24,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final src = imageUrl.trim();
    final image = src.isEmpty
        ? initial()
        : CachedNetworkImage(
            imageUrl: src,
            width: w,
            height: h,
            fit: BoxFit.cover,
            fadeInDuration: const Duration(milliseconds: 350),
            placeholder: (context, url) => initial(),
            errorWidget: (context, url, error) => initial(),
          );

    return ClipRRect(borderRadius: BorderRadius.circular(4), child: image);
  }

  Widget _activityItem({
    required BuildContext context,
    required MyListEntry entry,
    required String title,
    required String type,
    required String status,
    required String score,
    required String date,
  }) {
    final media = _mediaFromMyListEntry(entry);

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
      child: _activityCard(
        title: title,
        imageUrl: entry.imageUrl,
        type: type,
        status: status,
        score: score,
        date: date,
      ),
    );
  }

  Widget _activityCard({
    required String title,
    required String imageUrl,
    required String type,
    required String status,
    required String score,
    required String date,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: panelColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          _poster(title, imageUrl),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: lightBlue,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${Labels.status(status)}  /  $type',
                  style: const TextStyle(color: softText, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  date,
                  style: const TextStyle(color: mutedText, fontSize: 12),
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          // SCORE
          Container(
            width: 54,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  score,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Text(
                  'SKOR',
                  style: TextStyle(
                    color: mutedText,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
