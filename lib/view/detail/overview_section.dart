part of '../media_detail_page.dart';

/// Tab Ringkasan (sinopsis, trailer, informasi) dan tab Pemeran.
mixin _OverviewMixin on _DetailStateBase {
  Future<void> _loadApiDetail() async {
    try {
      final result = await _detailController.load(widget.media);
      if (!mounted) return;
      setState(() {
        _apiDetail = result;
        _detailLoading = false;
        _detailError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _detailLoading = false;
        _detailError = friendlyError(e);
      });
    }
  }

  // ----------------------------------------------------------
  // TAB 1: OVERVIEW
  // ----------------------------------------------------------

  Widget _buildOverview(bool wide) {
    final detail = _apiDetail;

    final apiSynopsis = detail?.synopsis?.trim() ?? '';
    final catalogSynopsis = widget.media.overview?.trim() ?? '';

    final synopsis = apiSynopsis.isNotEmpty
        ? apiSynopsis.replaceAll(RegExp(r'<[^>]*>'), '').trim()
        : catalogSynopsis.isNotEmpty
        ? catalogSynopsis
        : 'Sinopsis belum tersedia.';

    final rows =
        detail?.information.entries.toList() ?? <MapEntry<String, String>>[];

    // Gunakan metadata katalog hanya jika API detail tidak
    // menyediakan informasi apa pun.
    if (rows.isEmpty) {
      rows.add(MapEntry('Type', _type));

      if (widget.media.releaseYear != null) {
        rows.add(MapEntry('Year', widget.media.releaseYear.toString()));
      }

      if (widget.media.genres.isNotEmpty) {
        rows.add(MapEntry('Genres', widget.media.genres.join(', ')));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (detail?.trailerKey != null) ...[
          _buildTrailer(detail!.trailerKey!),
          const SizedBox(height: 16),
        ],

        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('Sinopsis'),
              const SizedBox(height: 10),
              Text(
                synopsis,
                style: const TextStyle(
                  color: softText,
                  fontSize: 15,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _label('Informasi'),
                  const Spacer(),
                  if (_detailLoading)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),

              if (_detailError != null && detail == null) ...[
                const SizedBox(height: 10),
                Text(
                  'Informasi detail gagal dimuat: $_detailError',
                  style: const TextStyle(color: mutedText, fontSize: 13),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () {
                    setState(() => _detailLoading = true);
                    _loadApiDetail();
                  },
                  child: const Text('Coba lagi'),
                ),
              ] else ...[
                const SizedBox(height: 10),
                for (int i = 0; i < rows.length; i++)
                  _infoRow(
                    Labels.infoLabel(rows[i].key),
                    rows[i].value,
                    last: i == rows.length - 1,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTrailer(String videoId) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('Trailer'),
          const SizedBox(height: 10),
          TrailerPlayer(key: ValueKey(videoId), videoId: videoId),
        ],
      ),
    );
  }

  Widget _infoRow(String title, String value, {bool last = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFF242427))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              title,
              style: const TextStyle(color: mutedText, fontSize: 14),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: softText,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // TAB 2: CAST
  // ----------------------------------------------------------

  Widget _buildCast() {
    final cast = _apiDetail?.cast ?? const <MediaCastMember>[];
    if (_detailLoading && cast.isEmpty) {
      return _card(
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(18),
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }
    if (cast.isEmpty) {
      return _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Data cast belum tersedia dari sumber API untuk judul ini.',
              style: TextStyle(color: mutedText, fontSize: 14),
            ),
            if (_detailError != null) ...[
              const SizedBox(height: 8),
              Text(
                _detailError!,
                style: const TextStyle(color: mutedText, fontSize: 12),
              ),
              TextButton(
                onPressed: () {
                  setState(() => _detailLoading = true);
                  _loadApiDetail();
                },
                child: const Text('Coba lagi'),
              ),
            ],
          ],
        ),
      );
    }
    return Column(
      children: [
        for (final member in cast)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _card(
              child: Row(
                children: [
                  _castImage(member.imageUrl, member.name),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          member.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          member.role,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: mutedText,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (member.secondaryName != null) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            member.secondaryName!,
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: lightBlue,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            member.secondaryRole ?? 'Pengisi Suara',
                            style: const TextStyle(
                              color: mutedText,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _castImage(member.secondaryImageUrl, member.secondaryName!),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _castImage(String? url, String name) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: 48,
        height: 58,
        child: url != null && url.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (context, url) => _avatar(name, size: 48),
                errorWidget: (context, url, error) => _avatar(name, size: 48),
              )
            : _avatar(name, size: 48),
      ),
    );
  }
}
