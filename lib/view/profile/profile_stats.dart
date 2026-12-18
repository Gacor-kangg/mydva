part of '../profile_page.dart';

/// Kartu statistik per jenis media.
mixin _ProfileStatsMixin on _ProfileBase {
  // ============================================================
  // STATISTICS CARD
  // ============================================================

  Widget _statisticsCard({required String title, required _Stats stats}) {
    final percent = stats.total == 0
        ? 0
        : (stats.completed / stats.total * 100).round();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panelColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // TITLE + TOTAL
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Text(
                stats.total.toString(),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                stats.total == 1 ? 'title' : 'titles',
                style: const TextStyle(color: mutedText, fontSize: 12),
              ),
            ],
          ),

          const SizedBox(height: 14),

          _progressBar(stats),

          const SizedBox(height: 8),

          Text(
            '$percent% selesai',
            style: const TextStyle(color: mutedText, fontSize: 12),
          ),

          const SizedBox(height: 12),

          _statRow(Labels.status(MyListStatus.watching), stats.watching, green),
          _statRow(
            Labels.status(MyListStatus.completed),
            stats.completed,
            blue,
          ),
          _statRow(Labels.status(MyListStatus.onHold), stats.onHold, yellow),
          _statRow(Labels.status(MyListStatus.dropped), stats.dropped, red),
          _statRow(
            Labels.status(MyListStatus.planToWatch),
            stats.planToWatch,
            grey,
          ),
        ],
      ),
    );
  }

  Widget _progressBar(_Stats s) {
    final segments = <MapEntry<int, Color>>[
      MapEntry(s.completed, blue),
      MapEntry(s.watching, green),
      MapEntry(s.onHold, yellow),
      MapEntry(s.dropped, red),
      MapEntry(s.planToWatch, grey),
    ].where((segment) => segment.key > 0).toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 8,
        width: double.infinity,
        child: ColoredBox(
          color: borderColor,
          child: segments.isEmpty
              ? null
              : TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1000),
                  curve: Curves.easeOutCubic,
                  builder: (context, t, _) => FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: t,
                    child: Row(
                      children: [
                        for (final segment in segments)
                          Expanded(
                            flex: segment.key,
                            child: ColoredBox(color: segment.value),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _statRow(String title, int value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(color: Color(0xFFBDBDBD), fontSize: 13),
            ),
          ),
          Text(
            value.toString(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
