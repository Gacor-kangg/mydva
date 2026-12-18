part of '../profile_page.dart';

/// Kolom samping: tentang, detail akun, dan daftar My List.
mixin _ProfileSidebarMixin on _ProfileBase {
  // ============================================================
  // SIDEBAR
  // ============================================================

  Widget _buildSidebar(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ABOUT
        _sectionCard(
          title: 'Tentang',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (_profile['bio'] ?? '').toString().trim().isEmpty
                    ? 'Belum ada biografi.'
                    : _profile['bio'].toString(),
                style: const TextStyle(
                  color: softText,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // DETAILS
        _sectionCard(
          title: 'Detail',
          child: Column(
            children: [
              _infoRow(
                title: 'Email',
                value: _user?.email ?? 'Tidak diketahui',
              ),
              _infoRow(title: 'Bergabung', value: _joinedDate()),
              _infoRow(
                title: 'Jenis List',
                value:
                    '${[_film.total, _series.total, _anime.total, _jDrama.total, _kDrama.total].where((v) => v > 0).length}',
                last: true,
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // MEDIA LISTS
        _sectionCard(
          title: 'My List',
          child: Column(
            children: [
              _listButton(context, 'List Film', _film.total, 'Film'),
              const SizedBox(height: 8),
              _listButton(context, 'List Series', _series.total, 'Series'),
              const SizedBox(height: 8),
              _listButton(context, 'List J-Drama', _jDrama.total, 'J-Drama'),
              const SizedBox(height: 8),
              _listButton(context, 'List K-Drama', _kDrama.total, 'K-Drama'),
              const SizedBox(height: 8),
              _listButton(context, 'List Anime', _anime.total, 'Anime'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _infoRow({
    required String title,
    required String value,
    bool last = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFF242427))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(color: mutedText, fontSize: 14)),
          Text(
            value,
            style: const TextStyle(
              color: softText,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _listButton(
    BuildContext context,
    String text,
    int count,
    String type,
  ) {
    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        hoverColor: const Color(0x224A6FC3),
        onTap: () => _openMyListHistory(context, type),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                '$count ${count == 1 ? 'title' : 'titles'}',
                style: const TextStyle(color: lightBlue, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
