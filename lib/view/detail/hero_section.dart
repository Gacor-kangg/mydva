part of '../media_detail_page.dart';

/// Header, poster, skor, dan panel My List di bagian atas halaman.
mixin _HeroMixin on _DetailStateBase, _MyListMixin {
  Future<void> _shareMedia() async {
    final media = widget.media;
    final details = <String>[
      media.getDisplayTitle(),
      'Kategori: ${media.mediaType}',
      if (_apiScore != null)
        'Rating: ${_apiScore!.toStringAsFixed(1)}/10${_ratingSource != null ? ' ($_ratingSource)' : ''}',
      if (media.overview?.trim().isNotEmpty == true)
        'Sinopsis: ${media.overview!.trim()}',
      if (media.imageUrl.trim().isNotEmpty) 'Poster: ${media.imageUrl.trim()}',
      '\nDibagikan melalui MYDVA',
    ];

    try {
      await SharePlus.instance.share(
        ShareParams(title: media.getDisplayTitle(), text: details.join('\n')),
      );
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Gagal membagikan informasi media: ${friendlyError(error)}',
        );
      }
    }
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: panelColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          TextButton(
            onPressed: () => Navigator.maybePop(context),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            ),
            child: const Text(
              'Kembali',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            'DETAIL',
            style: TextStyle(
              color: mutedText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 2,
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Bagikan media',
            onPressed: _shareMedia,
            icon: const Icon(Icons.share_outlined, color: Colors.white),
          ),
        ],
      ),
    );
  }

  void _openPosterViewer() {
    final imageUrl = widget.media.imageUrl.trim();
    final isValidUrl =
        imageUrl.startsWith('https://') || imageUrl.startsWith('http://');

    if (!isValidUrl) {
      _showMessage('Poster tidak tersedia untuk diperbesar.');
      return;
    }

    showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Positioned.fill(
              child: PhotoView(
                imageProvider: CachedNetworkImageProvider(imageUrl),
                backgroundDecoration: const BoxDecoration(color: Colors.black),
                minScale: PhotoViewComputedScale.contained,
                maxScale: PhotoViewComputedScale.covered * 3,
                loadingBuilder: (context, event) => const Center(
                  child: CircularProgressIndicator(color: lightBlue),
                ),
                errorBuilder: (context, error, stackTrace) => const Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white70,
                    size: 48,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 28,
              right: 16,
              child: IconButton(
                tooltip: 'Tutup',
                onPressed: () => Navigator.of(dialogContext).pop(),
                icon: const Icon(Icons.close, color: Colors.white, size: 28),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHero(bool wide) {
    final media = widget.media;

    final poster = GestureDetector(
      onTap: () => _openPosterViewer(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: PosterImage(media: media, width: 210, height: 300, textSize: 64),
      ),
    );

    final apiInfo = _apiDetail?.information ?? const <String, String>{};
    final metaParts = <String>[
      if (media.releaseYear != null) media.releaseYear.toString(),
      if (apiInfo['Duration']?.trim().isNotEmpty == true) apiInfo['Duration']!,
      if (apiInfo['Genres']?.trim().isNotEmpty == true) apiInfo['Genres']!,
    ];

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0x224A6FC3),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: const Color(0x664A6FC3)),
          ),
          child: Text(
            _type.toUpperCase(),
            style: const TextStyle(
              color: lightBlue,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          media.title,
          style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        if (metaParts.isNotEmpty)
          Text(
            metaParts.join('  /  '),
            style: const TextStyle(color: mutedText, fontSize: 14),
          ),
        const SizedBox(height: 18),
        _buildScoreRow(),
        const SizedBox(height: 20),
        _buildMyListPanel(),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1D2B4A), Color(0xFF151516)],
        ),
      ),
      child: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                poster,
                const SizedBox(width: 28),
                Expanded(child: info),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: poster),
                const SizedBox(height: 20),
                info,
              ],
            ),
    );
  }

  Widget _buildScoreRow() {
    final score = _apiScore;
    final source = _ratingSource ?? 'API';
    final votes = _voteCount;

    final formattedVotes = votes.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => ',',
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          score != null ? '${score.toStringAsFixed(1)}/10' : '-',
          style: const TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.w800,
            height: 1,
          ),
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                source,
                style: const TextStyle(
                  color: mutedText,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              if (votes > 0) const SizedBox(height: 2),
              if (votes > 0)
                Text(
                  '$formattedVotes rating',
                  style: const TextStyle(color: softText, fontSize: 13),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  // MY LIST: status, skor, progress
  // ----------------------------------------------------------

  Widget _buildMyListPanel() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0x99101012),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('My List'),
          const SizedBox(height: 12),

          // STATUS
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _statuses)
                _choiceChip(
                  label: Labels.status(s),
                  selected: _status == s,
                  onTap: () => setState(() {
                    _status = s;
                    _saved = false;
                  }),
                ),
            ],
          ),

          const SizedBox(height: 16),

          // SKOR 1 - 10
          const Text(
            'Skormu',
            style: TextStyle(color: mutedText, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (int i = 1; i <= 10; i++)
                _choiceChip(
                  label: '$i',
                  selected: _myScore == i,
                  minWidth: 38,
                  onTap: () => setState(() {
                    _myScore = _myScore == i ? null : i;
                    _saved = false;
                  }),
                ),
            ],
          ),

          // PROGRESS (series / anime)
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: _hasProgress ? _buildProgressControl() : const SizedBox(),
          ),

          const SizedBox(height: 16),

          // SAVE & REMOVE
          Row(
            children: [
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  child: FilledButton(
                    onPressed: (_loadingList || _saving) ? null : _saveToMyList,
                    style: FilledButton.styleFrom(
                      backgroundColor: _saved ? const Color(0xFF3FA35B) : blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        _saving
                            ? 'Menyimpan...'
                            : (_saved ? 'Tersimpan' : 'Simpan ke My List'),
                        key: ValueKey(_saving ? 'saving' : _saved),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ),

              if (_inList) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : _removeFromMyList,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color.fromARGB(255, 200, 34, 73),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    child: const Text(
                      'Hapus',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProgressControl() {
    final max = _maxEpisodes;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 340;

          final progressInput = SizedBox(
            width: isNarrow ? 90 : 110,
            child: Center(
              child: _editingProgress
                  ? TextField(
                      controller: _progressController,
                      focusNode: _progressFocus,
                      onTapOutside: _dismissKeyboard,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        TextInputFormatter.withFunction((oldValue, newValue) {
                          final limit = _maxEpisodes;
                          final n = int.tryParse(newValue.text);

                          if (limit == null || n == null || n <= limit) {
                            return newValue;
                          }

                          final t = '$limit';
                          return TextEditingValue(
                            text: t,
                            selection: TextSelection.collapsed(
                              offset: t.length,
                            ),
                          );
                        }),
                      ],
                      textAlign: TextAlign.center,
                      onSubmitted: (_) => _commitProgress(),
                      cursorColor: Colors.white,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                        suffixText: max == null ? null : '/ $max',
                        suffixStyle: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: const BorderSide(
                            color: Color.fromARGB(255, 193, 193, 198),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: const BorderSide(color: blue),
                        ),
                      ),
                    )
                  : MouseRegion(
                      cursor: SystemMouseCursors.text,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _startEditProgress,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: borderColor),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              max == null ? '$_progress' : '$_progress / $max',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          );

          final controls = Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _stepButton('-', () {
                if (_progress > 0) {
                  setState(() {
                    _progress--;
                    _saved = false;
                  });
                }
              }),
              progressInput,
              _stepButton('+', () {
                if (max == null || _progress < max) {
                  setState(() {
                    _progress++;
                    _saved = false;
                  });
                }
              }),
            ],
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isNarrow) ...[
                const Text(
                  'Episode ditonton',
                  style: TextStyle(color: mutedText, fontSize: 12),
                ),
                const SizedBox(height: 10),
                controls,
              ] else
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    const Text(
                      'Episode ditonton',
                      style: TextStyle(color: mutedText, fontSize: 12),
                    ),
                    controls,
                  ],
                ),

              if (_maxIsAiredOnly)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Masih tayang, batasnya episode yang sudah tayang.',
                    style: TextStyle(color: mutedText, fontSize: 11),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _stepButton(String text, VoidCallback onTap) {
    return Material(
      color: const Color.fromARGB(255, 172, 172, 177),
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        hoverColor: const Color.fromARGB(154, 227, 228, 232),
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: borderColor),
          ),
          child: Text(
            text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}