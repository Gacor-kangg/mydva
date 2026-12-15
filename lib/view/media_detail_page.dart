import 'dart:async';
  import '../utils/error_message.dart';
  import 'package:flutter/material.dart';
  import 'package:flutter/services.dart';
  import 'package:photo_view/photo_view.dart';
  import 'package:cached_network_image/cached_network_image.dart';
  import 'package:share_plus/share_plus.dart';
  import 'package:firebase_auth/firebase_auth.dart';
  import 'package:cloud_firestore/cloud_firestore.dart';
  import 'trailer_player.dart';

  import '../controllers/media_feedback_controller.dart';
  import '../controllers/media_detail_controller.dart';
  import '../models/media_detail_model.dart';
  import '../repositories/media_feedback_repository.dart';
  import '../services/media_feedback_service.dart';

  import '../controllers/my_list_controller.dart';
  import '../models/media_model.dart';
  import '../repositories/my_list_repository.dart';
  import '../repositories/user_repository.dart';
  import '../services/my_list_service.dart';
  import '../services/user_service.dart';
  import '../utils/labels.dart';
  import '../services/moderation_service.dart';
  import 'report_dialog.dart';
  import 'poster_image.dart';
  import 'ui_effects.dart';

  class _Review {
    final String id, uid, user, text;
    final int? score;
    final DateTime date;
    final bool spoiler;
    final int helpful;
    final bool helpedByMe;
    _Review({
      required this.id,
      required this.uid,
      required this.user,
      required this.text,
      required this.score,
      required this.date,
      required this.spoiler,
      required this.helpful,
      required this.helpedByMe,
    });
  }

  class _Comment {
    final String id, uid, user, text;
    final DateTime date;
    final String? parentDiscussionId;

    _Comment({
      required this.id,
      required this.uid,
      required this.user,
      required this.text,
      required this.date,
      this.parentDiscussionId,
    });
  }

  // ============================================================
  // HALAMAN DETAIL
  // ============================================================

  class MediaDetailPage extends StatefulWidget {
    final MediaModel media;

    const MediaDetailPage({super.key, required this.media});

    @override
    State<MediaDetailPage> createState() => _MediaDetailPageState();
  }

  class _MediaDetailPageState extends State<MediaDetailPage> {
    final TextEditingController _replyController =
      TextEditingController();
    String? _replyingDiscussionId;
    // ----------------------------------------------------------
    // COLORS
    // ----------------------------------------------------------

    static const Color backgroundColor = Color(0xFF0B0B0C);
    static const Color panelColor = Color(0xFF151516);
    static const Color cardColor = Color(0xFF1B1B1D);
    static const Color borderColor = Color(0xFF2A2A2D);

    static const Color blue = Color(0xFF4A6FC3);
    static const Color lightBlue = Color(0xFF9DBEFF);

    static const Color mutedText = Color(0xFF8E8E93);
    static const Color softText = Color(0xFFC8C8CC);

    static const List<String> _statuses = [
      'Watching',
      'Completed',
      'On-Hold',
      'Dropped',
      'Plan to Watch',
    ];

    static const List<String> _tabLabels = [
      'Ringkasan',
      'Pemeran',
      'Review',
      'Diskusi',
    ];

    // static const List<String> _months = [
    //   'Jan',
    //   'Feb',
    //   'Mar',
    //   'Apr',
    //   'May',
    //   'Jun',
    //   'Jul',
    //   'Aug',
    //   'Sep',
    //   'Oct',
    //   'Nov',
    //   'Dec',
    // ];

    // ----------------------------------------------------------
    // STATE
    // ----------------------------------------------------------

    final MediaDetailController _detailController = MediaDetailController();
    MediaDetailModel? _apiDetail;
    bool _detailLoading = true;
    String? _detailError;
    int _tab = 0;

    // My List
    String? _status;
    int? _myScore;
    int _progress = 0;
    final TextEditingController _progressController = TextEditingController();
    final FocusNode _progressFocus = FocusNode();
    bool _editingProgress = false;
    bool _saved = false;
    bool _inList = false; // sudah tersimpan di database
    bool _loadingList = true; // sedang memuat My List dari database
    bool _saving = false; // sedang menyimpan/menghapus

    final MyListController _myListController = MyListController(
      repository: MyListRepository(service: MyListService()),
    );
    final UserRepository _userRepository = UserRepository(service: UserService());
    String _username = UserService.fallbackUsername;

    // Reviews
    String _sort = 'Most Helpful';
    bool _newReviewSpoiler = false;

    // Status tampilan review disimpan per id di State. Objek _Review dibuat
    // ulang dari snapshot Firestore setiap rebuild, jadi tidak boleh menyimpan
    // status ini (kalau tidak, tombol Show/Read more langsung tereset).
    final Set<String> _revealedSpoilerIds = {};
    final Set<String> _expandedReviewIds = {};

    // Moderasi: konten dari pengguna yang diblokir dan konten yang sudah
    // dilaporkan disembunyikan dari tampilan.
    final ModerationService _moderation = ModerationService();
    Set<String> _blockedUids = {};
    Set<String> _hiddenIds = {};
    StreamSubscription<Set<String>>? _blockedSub;
    StreamSubscription<Set<String>>? _hiddenSub;
    final TextEditingController _reviewController = TextEditingController();
    // Feedback disimpan permanen di Cloud Firestore.
    final TextEditingController _commentController = TextEditingController();
    final MediaFeedbackController _feedback = MediaFeedbackController(
      repository: MediaFeedbackRepository(service: MediaFeedbackService()),
    );
    bool _feedbackBusy = false;
    String? get _uid => FirebaseAuth.instance.currentUser?.uid;

    String get _type => widget.media.genre ?? 'Film';
    bool get _hasProgress => _type != 'Film';

    int? get _totalEpisodes {
      final raw = _apiDetail?.information['Episodes'];
      final match = RegExp(r'\d+').firstMatch(raw ?? '');
      final total = int.tryParse(match?.group(0) ?? '');

      return (total != null && total > 0) ? total : null;
    }
    int? get _airedEpisodes {
      final text = _apiDetail?.information['Next Episode'] ?? '';
      final next = int.tryParse(RegExp(r'\d+').firstMatch(text)?.group(0) ?? '');
      return (next != null && next > 1) ? next - 1 : null;
    }

    int? get _maxEpisodes => _totalEpisodes ?? _airedEpisodes;

    bool get _maxIsAiredOnly => _totalEpisodes == null && _airedEpisodes != null;

    @override
    void initState() {
      super.initState();

      _progressFocus.addListener(_handleProgressFocus);

      _loadApiDetail();
      _loadMyList();
      _loadUsername();
      _listenModeration();
    }

    void _handleProgressFocus() {
      if (!mounted) return;

      if (!_progressFocus.hasFocus && _editingProgress) {
        _commitProgress();
      }
    }

    Future<void> _loadApiDetail() async {
      try {
        final result = await _detailController.load(widget.media);
        if (!mounted) return;
        setState(() { _apiDetail = result; _detailLoading = false; _detailError = null; });
      } catch (e) {
        if (!mounted) return;
        setState(() { _detailLoading = false; _detailError = friendlyError(e); });
      }
    }

    // ----------------------------------------------------------
    // DATABASE: My List dan username
    // ----------------------------------------------------------

    void _showMessage(String message) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }

    String _formatDate(DateTime date) {
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays == 0) {
        return 'Hari ini';
      } else if (difference.inDays == 1) {
        return 'Kemarin';
      } else if (difference.inDays < 7) {
        return '${difference.inDays} hari lalu';
      }

      return '${date.day}/${date.month}/${date.year}';
    }

    Future<void> _loadMyList() async {
      final entry = await _myListController.load(
        widget.media,
        onError: (message) {
          if (mounted) _showMessage(message);
        },
      );

      if (!mounted) return;

      setState(() {
        _loadingList = false;
        if (entry != null) {
          _inList = true;
          _saved = true;
          _status = _statuses.contains(entry.status) ? entry.status : null;
          _myScore = entry.score;
          _progress = entry.progress;
        }
      });
    }

    void _startEditProgress() {
      _progressController.text = '$_progress';
      _progressController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _progressController.text.length,
      );
      setState(() => _editingProgress = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _progressFocus.requestFocus();
      });
    }

    void _commitProgress() {
      if (!_editingProgress) return;

      final max = _maxEpisodes;
      var value = int.tryParse(_progressController.text.trim()) ?? _progress;
      if (value < 0) value = 0;
      if (max != null && value > max) value = max;

      setState(() {
        _editingProgress = false;
        if (value != _progress) {
          _progress = value;
          _saved = false;
        }
      });
    }

    Future<void> _loadUsername() async {
      final name = await _userRepository.getCurrentUsername();
      if (!mounted) return;
      setState(() => _username = name);
    }

    Future<void> _saveToMyList() async {
      final status = _status;

      if (status == null) {
        _showMessage('Pilih status dulu sebelum menyimpan.');
        return;
      }

      final uid = _uid;

      if (uid == null) {
        _showMessage('Silakan login terlebih dahulu.');
        return;
      }

      setState(() => _saving = true);

      final error = await _myListController.save(
        media: widget.media,
        status: status,
        score: _myScore,
        progress: _progress,
        totalEpisodes: _maxEpisodes,
      );

      if (!mounted) return;

      if (error != null) {
        setState(() => _saving = false);
        _showMessage(error);
        return;
      }

      try {
        await _feedback.updateMyReviewScore(
          mediaKey: widget.media.mediaKey,
          uid: uid,
          score: _myScore,
        );
        await _feedback.setMyRating(
          mediaKey: widget.media.mediaKey,
          uid: uid,
          score: _myScore,
        );

        if (!mounted) return;

        setState(() {
          _saving = false;
          _saved = true;
          _inList = true;
        });

        _showMessage('My List dan skor review berhasil diperbarui.');
      } catch (e) {
        if (!mounted) return;

        setState(() {
          _saving = false;
          _saved = true;
          _inList = true;
        });

        _showMessage(
          'My List tersimpan, tetapi skor review gagal diperbarui: ${friendlyError(e)}',
        );
      }
    }

    Future<void> _removeFromMyList() async {
      setState(() => _saving = true);

      final error = await _myListController.remove(widget.media);

      if (!mounted) return;

      setState(() {
        _saving = false;
        if (error == null) {
          _inList = false;
          _saved = false;
          _status = null;
          _myScore = null;
          _progress = 0;
        }
      });
      _showMessage(error ?? 'Dihapus dari My List.');
    }

    void _listenModeration() {
      _blockedSub = _moderation.blockedUids().listen(
        (ids) {
          if (mounted) setState(() => _blockedUids = ids);
        },
        onError: (_) {},
      );
      _hiddenSub = _moderation.hiddenIds().listen(
        (ids) {
          if (mounted) setState(() => _hiddenIds = ids);
        },
        onError: (_) {},
      );
    }

    /// False bila konten berasal dari pengguna yang diblokir atau sudah dilaporkan.
    bool _isVisible(String authorUid, String contentId) =>
        !_blockedUids.contains(authorUid) && !_hiddenIds.contains(contentId);

    @override
    void dispose() {
      _blockedSub?.cancel();
      _hiddenSub?.cancel();
      _progressFocus.removeListener(_handleProgressFocus);

      _reviewController.dispose();
      _commentController.dispose();
      _replyController.dispose();
      _detailController.dispose();
      _progressController.dispose();
      _progressFocus.dispose();

      super.dispose();
    }

    // ----------------------------------------------------------
    // HELPERS
    // ----------------------------------------------------------
    
    // Rating/jumlah vote: pakai data detail dari API bila ada (selalu lengkap),
    // jika tidak, pakai data dari daftar. Halaman yang dibuka dari My List
    // hanya membawa metadata dasar, jadi data detail yang melengkapinya.
    bool get _useDetailRating => _apiDetail?.rating != null;

    double? get _ratingValue => _apiDetail?.rating ?? widget.media.rating;

    int get _ratingScale =>
        (_useDetailRating ? _apiDetail?.ratingScale : widget.media.ratingScale) ??
        10;

    String? get _ratingSource =>
        _useDetailRating ? _apiDetail?.ratingSource : widget.media.ratingSource;

    int get _voteCount {
      final fromDetail = _apiDetail?.voteCount ?? 0;
      final fromList = widget.media.voteCount ?? 0;
      return fromDetail > fromList ? fromDetail : fromList;
    }

    double? get _apiScore {
      final rating = _ratingValue;

      if (rating == null) return null;

      return (_ratingScale == 100 ? rating / 10 : rating).clamp(0.0, 10.0);
    }


    // ----------------------------------------------------------
    // BUILD
    // ----------------------------------------------------------

    @override
    Widget build(BuildContext context) {
      return Scaffold(
        backgroundColor: backgroundColor,
        body: SafeArea(
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: Column(
              children: [
                _buildHeader(context),
                Expanded(
                  child: SingleChildScrollView(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1100),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final wide = constraints.maxWidth >= 800;

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Reveal(child: _buildHero(wide)),
                                  const SizedBox(height: 24),
                                  Reveal(
                                    delay: const Duration(milliseconds: 120),
                                    child: _buildTabBar(),
                                  ),
                                  const SizedBox(height: 18),
                                  Reveal(
                                    delay: const Duration(milliseconds: 200),
                                    child: _buildTabContent(wide),
                                  ),
                                  const SizedBox(height: 40),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Future<void> _shareMedia() async {
      final media = widget.media;
      final details = <String>[
        media.getDisplayTitle(),
        'Kategori: ${media.mediaType}',
        if (_apiScore != null)
          'Rating: ${_apiScore!.toStringAsFixed(1)}/10${_ratingSource != null ? ' ($_ratingSource)' : ''}',
        if (media.overview?.trim().isNotEmpty == true)
          'Sinopsis: ${media.overview!.trim()}',
        if (media.imageUrl.trim().isNotEmpty)
          'Poster: ${media.imageUrl.trim()}',
        '\nDibagikan melalui MYDVA',
      ];

      try {
        await SharePlus.instance.share(
          ShareParams(
            title: media.getDisplayTitle(),
            text: details.join('\n'),
          ),
        );
      } catch (error) {
        if (mounted) {
          _showMessage('Gagal membagikan informasi media: ${friendlyError(error)}');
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
      final isValidUrl = imageUrl.startsWith('https://') ||
          imageUrl.startsWith('http://');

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
                  backgroundDecoration: const BoxDecoration(
                    color: Colors.black,
                  ),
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
          child: PosterImage(
            media: media,
            width: 210,
            height: 300,
            textSize: 64,
          ),
        ),
      );

      final apiInfo = _apiDetail?.information ?? const <String, String>{};
      final metaParts = <String>[
        if (media.releaseYear != null)
          media.releaseYear.toString(),
        if (apiInfo['Duration']?.trim().isNotEmpty == true)
          apiInfo['Duration']!,
        if (apiInfo['Genres']?.trim().isNotEmpty == true)
          apiInfo['Genres']!,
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
                  style: const TextStyle(
                    color: softText,
                    fontSize: 13,
                  ),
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
                      onPressed: (_loadingList || _saving)
                          ? null
                          : _saveToMyList,
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            _saved ? const Color(0xFF3FA35B) : blue,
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
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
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
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          TextInputFormatter.withFunction(
                            (oldValue, newValue) {
                              final limit = _maxEpisodes;
                              final n = int.tryParse(newValue.text);

                              if (limit == null ||
                                  n == null ||
                                  n <= limit) {
                                return newValue;
                              }

                              final t = '$limit';
                              return TextEditingValue(
                                text: t,
                                selection: TextSelection.collapsed(
                                  offset: t.length,
                                ),
                              );
                            },
                          ),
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
                                max == null
                                    ? '$_progress'
                                    : '$_progress / $max',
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
                    style: TextStyle(
                      color: mutedText,
                      fontSize: 12,
                    ),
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
                        style: TextStyle(
                          color: mutedText,
                          fontSize: 12,
                        ),
                      ),
                      controls,
                    ],
                  ),

                if (_maxIsAiredOnly)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Masih tayang, batasnya episode yang sudah tayang.',
                      style: TextStyle(
                        color: mutedText,
                        fontSize: 11,
                      ),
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

    /// Chip pilihan dengan perubahan warna yang halus.
    Widget _choiceChip({
      required String label,
      required bool selected,
      required VoidCallback onTap,
      double minWidth = 0,
    }) {
      return AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        constraints: BoxConstraints(minWidth: minWidth),
        decoration: BoxDecoration(
          color: selected ? blue : cardColor,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: selected ? blue : borderColor),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            hoverColor: const Color(0x224A6FC3),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? Colors.white : softText,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      );
    }

    // ----------------------------------------------------------
    // TAB BAR
    // ----------------------------------------------------------

    Widget _buildTabBar() {
      return Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: borderColor)),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [for (int i = 0; i < _tabLabels.length; i++) _tabItem(i)],
          ),
        ),
      );
    }

    Widget _tabItem(int index) {
      final selected = _tab == index;

      String label = _tabLabels[index];

      return InkWell(
        onTap: () => setState(() => _tab = index),
        hoverColor: const Color(0x114A6FC3),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? lightBlue : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 220),
            style: TextStyle(
              color: selected ? Colors.white : mutedText,
              fontSize: 15,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
            child: Text(label),
          ),
        ),
      );
    }

    // ----------------------------------------------------------
    // TAB CONTENT (berganti dengan fade)
    // ----------------------------------------------------------

    Widget _buildTabContent(bool wide) {
      final Widget content;

      switch (_tab) {
        case 0:
          content = _buildOverview(wide);
          break;
        case 1:
          content = _buildCast();
          break;
        case 2:
          content = _buildReviews();
          break;
        default:
          content = _buildDiscussion();
      }

      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (currentChild, previousChildren) {
          return Stack(
            alignment: Alignment.topLeft,
            children: [
              ...previousChildren,
              if (currentChild != null) currentChild,
            ],
          );
        },
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.02),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: SizedBox(
          key: ValueKey(_tab),
          width: double.infinity,
          child: content,
        ),
      );
    }

    Widget _label(String text) {
      return Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: mutedText,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.6,
        ),
      );
    }

    Widget _card({required Widget child}) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: panelColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor),
        ),
        child: child,
      );
    }

    Widget _initialAvatar(String name, {double size = 38}) {
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: Color(0xFF26262A),
          shape: BoxShape.circle,
        ),
        child: Text(
          name.isEmpty ? '?' : name[0].toUpperCase(),
          style: TextStyle(
            color: lightBlue,
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    Widget _avatar(
      String name, {
      double size = 38,
      String? uid,
    }) {
      final cleanUid = uid?.trim() ?? '';
      if (cleanUid.isEmpty) {
        return _initialAvatar(name, size: size);
      }

      // Setiap avatar punya langganan sendiri (bukan stream broadcast yang
      // dibagi), dan URL terakhir disimpan di _photoCache sehingga foto
      // langsung tampil saat tab Review/Discussion dibuka kembali.
      return _UserPhotoAvatar(
        key: ValueKey('avatar-$cleanUid'),
        uid: cleanUid,
        size: size,
        service: _profileService,
        cache: _photoCache,
        fallback: _initialAvatar(name, size: size),
      );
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

      final rows = detail?.information.entries.toList() ??
          <MapEntry<String, String>>[];

      // Gunakan metadata katalog hanya jika API detail tidak
      // menyediakan informasi apa pun.
      if (rows.isEmpty) {
        rows.add(MapEntry('Type', _type));

        if (widget.media.releaseYear != null) {
          rows.add(
            MapEntry('Year', widget.media.releaseYear.toString()),
          );
        }

        if (widget.media.genres.isNotEmpty) {
          rows.add(
            MapEntry('Genres', widget.media.genres.join(', ')),
          );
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
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      ),
                  ],
                ),

                if (_detailError != null && detail == null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Informasi detail gagal dimuat: $_detailError',
                    style: const TextStyle(
                      color: mutedText,
                      fontSize: 13,
                    ),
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
        return _card(child: const Center(child: Padding(
          padding: EdgeInsets.all(18), child: CircularProgressIndicator(),
        )));
      }
      if (cast.isEmpty) {
        return _card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Data cast belum tersedia dari sumber API untuk judul ini.', style: TextStyle(color: mutedText, fontSize: 14)),
          if (_detailError != null) ...[
            const SizedBox(height: 8), Text(_detailError!, style: const TextStyle(color: mutedText, fontSize: 12)),
            TextButton(onPressed: () { setState(() => _detailLoading = true); _loadApiDetail(); }, child: const Text('Coba lagi')),
          ],
        ]));
      }
      return Column(children: [
        for (final member in cast) Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _card(child: Row(children: [
            _castImage(member.imageUrl, member.name), const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(member.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3), Text(member.role, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: mutedText, fontSize: 13)),
            ])),
            if (member.secondaryName != null) ...[
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(member.secondaryName!, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: lightBlue, fontSize: 14, fontWeight: FontWeight.w600)),
                Text(member.secondaryRole ?? 'Pengisi Suara', style: const TextStyle(color: mutedText, fontSize: 12)),
              ])),
              const SizedBox(width: 8), _castImage(member.secondaryImageUrl, member.secondaryName!),
            ],
          ])),
        ),
      ]);
    }

    Widget _castImage(String? url, String name) {
      return ClipRRect(borderRadius: BorderRadius.circular(6), child: SizedBox(
        width: 48, height: 58,
        child: url != null && url.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (context, url) => _avatar(name, size: 48),
                errorWidget: (context, url, error) => _avatar(name, size: 48),
              )
            : _avatar(name, size: 48),
      ));
    }

    // ----------------------------------------------------------
    // TAB 3: REVIEWS
    // ----------------------------------------------------------

    InputDecoration _inputDecoration(String hint) {
      return InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: mutedText, fontSize: 14),
        filled: true,
        fillColor: cardColor,
        contentPadding: const EdgeInsets.all(14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: blue),
        ),
      );
    }

    Widget _buildReviews() {
      return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _feedback.reviews(widget.media.mediaKey),
        builder: (context, snapshot) {
          if (snapshot.hasError) return _feedbackError(friendlyError(snapshot.error));
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final reviews = snapshot.data!.docs.map((doc) {
            final d = doc.data();
            final voters = List<String>.from(d['helpfulBy'] ?? const []);
            final ts = d['createdAt'];
            return _Review(
              id: doc.id,
              uid: '${d['uid'] ?? ''}',
              user: '${d['username'] ?? 'Pengguna'}',
              text: '${d['text'] ?? ''}',
              score: (d['score'] as num?)?.toInt(),
              date: ts is Timestamp ? ts.toDate() : DateTime.now(),
              spoiler: d['spoiler'] == true,
              helpful: voters.length,
              helpedByMe: _uid != null && voters.contains(_uid),
            );
          }).where((r) => _isVisible(r.uid, r.id)).toList();
          if (_sort == 'Most Helpful')
            reviews.sort((a, b) => b.helpful.compareTo(a.helpful));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('Tulis review'),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _reviewController,
                      maxLines: 4,
                      cursorColor: Colors.white,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: _inputDecoration(
                        'Tulis review kamu di sini...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _choiceChip(
                          label: 'Mengandung spoiler',
                          selected: _newReviewSpoiler,
                          onTap: () => setState(
                            () => _newReviewSpoiler = !_newReviewSpoiler,
                          ),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: _feedbackBusy ? null : _postReview,
                          style: FilledButton.styleFrom(
                            backgroundColor: blue,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Kirim Review'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Text(
                    'Urutkan',
                    style: TextStyle(color: mutedText, fontSize: 13),
                  ),
                  const SizedBox(width: 10),
                  for (final option in const ['Most Helpful', 'Newest']) ...[
                    _choiceChip(
                      label: Labels.sort(option),
                      selected: _sort == option,
                      onTap: () => setState(() => _sort = option),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              if (reviews.isEmpty)
                _emptyFeedback(
                  'Belum ada review. Jadilah yang pertama memberikan review.',
                ),
              for (final review in reviews)
                Reveal(key: ValueKey(review.id), child: _reviewCard(review)),
            ],
          );
        },
      );
    }

    Future<void> _postReview() async {
      final text = _reviewController.text.trim();
      final user = FirebaseAuth.instance.currentUser;
      if (text.isEmpty) {
        _showMessage('Review tidak boleh kosong.');
        return;
      }
      if (user == null) {
        _showMessage('Silakan login terlebih dahulu.');
        return;
      }
      setState(() => _feedbackBusy = true);
      try {
        await _feedback.addReview(
          mediaKey: widget.media.mediaKey,
          uid: user.uid,
          username: _username,
          text: text,
          spoiler: _newReviewSpoiler,
          score: _myScore,
        );
        if (!mounted) return;
        _reviewController.clear();
        if (mounted) setState(() => _newReviewSpoiler = false);
        if (mounted) _showMessage('Review berhasil dipublikasikan.');
      } catch (e) {
        if (mounted) _showMessage('Gagal menyimpan review: ${friendlyError(e)}');
      } finally {
        if (mounted) setState(() => _feedbackBusy = false);
      }
    }

    Future<String?> _editTextDialog({
      required String title,
      required String initialText,
    }) async {
      // Controller dimiliki oleh _EditTextDialog (di-dispose oleh State-nya),
      // sehingga aman saat animasi tutup dialog masih berjalan.
      final result = await showDialog<String>(
        context: context,
        builder: (dialogContext) => _EditTextDialog(
          title: title,
          initialText: initialText,
          decoration: _inputDecoration('Tulis perubahan...'),
        ),
      );
      if (result != null && result.trim().isEmpty) {
        _showMessage('Isi tidak boleh kosong.');
        return null;
      }
      return result;
    }

    Future<bool> _confirmFeedbackDelete(String label) async =>
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: panelColor,
            title: const Text(
              'Konfirmasi hapus',
              style: TextStyle(color: Colors.white),
            ),
            content: Text(
              'Yakin ingin menghapus $label?',
              style: const TextStyle(color: softText),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                child: const Text('Hapus'),
              ),
            ],
          ),
        ) ??
        false;

    Widget _ownerMenu({
      required VoidCallback onEdit,
      required VoidCallback onDelete,
    }) => SizedBox(
      width: 32,
      height: 32,
      child: PopupMenuButton<String>(
        tooltip: 'Kelola',
        color: cardColor,
        padding: EdgeInsets.zero,
        iconSize: 20,
        splashRadius: 18,
        offset: const Offset(0, 34),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: borderColor),
        ),
        icon: const Icon(Icons.more_vert, color: mutedText, size: 20),
        onSelected: (value) {
          if (value == 'edit') onEdit();
          if (value == 'delete') onDelete();
        },
        itemBuilder: (context) => const [
          PopupMenuItem(
            value: 'edit',
            child: Row(
              children: [
                Icon(Icons.edit_outlined, size: 18, color: Colors.white70),
                SizedBox(width: 10),
                Text('Edit', style: TextStyle(color: Colors.white)),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Icons.delete_outline, size: 18, color: Color(0xFFE57373)),
                SizedBox(width: 10),
                Text('Hapus', style: TextStyle(color: Color(0xFFE57373))),
              ],
            ),
          ),
        ],
      ),
    );

    /// Menu untuk konten milik orang lain: laporkan atau blokir penulisnya.
    Widget _reportMenu({
      required String uid,
      required String username,
      required VoidCallback onReport,
    }) => SizedBox(
      width: 32,
      height: 32,
      child: PopupMenuButton<String>(
        tooltip: 'Opsi',
        color: cardColor,
        padding: EdgeInsets.zero,
        iconSize: 20,
        splashRadius: 18,
        offset: const Offset(0, 34),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: borderColor),
        ),
        icon: const Icon(Icons.more_vert, color: mutedText, size: 20),
        onSelected: (value) {
          if (value == 'report') onReport();
          if (value == 'block') _blockUser(uid, username);
        },
        itemBuilder: (context) => const [
          PopupMenuItem(
            value: 'report',
            child: Row(
              children: [
                Icon(Icons.flag_outlined, size: 18, color: Colors.white70),
                SizedBox(width: 10),
                Text('Laporkan', style: TextStyle(color: Colors.white)),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'block',
            child: Row(
              children: [
                Icon(Icons.block, size: 18, color: Color(0xFFE57373)),
                SizedBox(width: 10),
                Text(
                  'Blokir pengguna',
                  style: TextStyle(color: Color(0xFFE57373)),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    Future<void> _report({
      required String type,
      required String targetId,
      required String targetUid,
      String? discussionId,
    }) async {
      final result = await showDialog<ReportResult>(
        context: context,
        builder: (_) => const ReportDialog(),
      );
      if (result == null) return;

      try {
        await _moderation.reportContent(
          mediaKey: widget.media.mediaKey,
          targetType: type,
          targetId: targetId,
          targetUid: targetUid,
          discussionId: discussionId,
          reason: result.reason,
          details: result.details,
        );
        _showMessage('Laporan terkirim. Konten ini disembunyikan dari tampilan Anda.');
      } catch (error) {
        _showMessage('Gagal mengirim laporan: ${friendlyError(error)}');
      }
    }

    Future<void> _blockUser(String uid, String username) async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: panelColor,
          title: Text(
            'Blokir $username?',
            style: const TextStyle(color: Colors.white),
          ),
          content: const Text(
            'Review, diskusi, dan balasan dari pengguna ini tidak akan '
            'ditampilkan lagi. Anda bisa membuka blokir kapan saja lewat '
            'Pengaturan.',
            style: TextStyle(color: Color(0xFFB8B8BD), height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF963434),
              ),
              child: const Text('Blokir'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;

      try {
        await _moderation.blockUser(uid: uid, username: username);
        _showMessage('$username diblokir. Kelola di Pengaturan.');
      } catch (error) {
        _showMessage('Gagal memblokir pengguna: ${friendlyError(error)}');
      }
    }

    Future<void> _editReview(_Review review) async {
      final text = await _editTextDialog(
        title: 'Edit review',
        initialText: review.text,
      );
      if (text == null || !mounted) return;
      try {
        await _feedback.updateReview(
          mediaKey: widget.media.mediaKey,
          reviewId: review.id,
          text: text,
          spoiler: review.spoiler,
          score: review.score,
        );
        if (mounted) _showMessage('Review berhasil diperbarui.');
      } catch (e) {
        if (mounted) _showMessage('Gagal mengedit review: ${friendlyError(e)}');
      }
    }

    Future<void> _deleteReview(_Review review) async {
      if (!await _confirmFeedbackDelete('review ini') || !mounted) return;
      try {
        await _feedback.deleteReview(
          mediaKey: widget.media.mediaKey,
          reviewId: review.id,
        );
        if (mounted) _showMessage('Review berhasil dihapus.');
      } catch (e) {
        if (mounted) _showMessage('Gagal menghapus review: ${friendlyError(e)}');
      }
    }

    Future<void> _editComment(_Comment comment) async {
      final text = await _editTextDialog(
        title: comment.parentDiscussionId == null
            ? 'Edit diskusi'
            : 'Edit balasan',
        initialText: comment.text,
      );
      if (text == null || !mounted) return;
      try {
        if (comment.parentDiscussionId == null) {
          await _feedback.updateDiscussion(
            mediaKey: widget.media.mediaKey,
            discussionId: comment.id,
            text: text,
          );
        } else {
          await _feedback.updateReply(
            mediaKey: widget.media.mediaKey,
            discussionId: comment.parentDiscussionId!,
            replyId: comment.id,
            text: text,
          );
        }
        if (mounted) _showMessage('Berhasil diperbarui.');
      } catch (e) {
        if (mounted) _showMessage('Gagal mengedit: ${friendlyError(e)}');
      }
    }

    Future<void> _deleteComment(_Comment comment) async {
      final isReply = comment.parentDiscussionId != null;
      if (!await _confirmFeedbackDelete(
            isReply ? 'balasan ini' : 'diskusi ini',
          ) ||
          !mounted)
        return;
      try {
        if (isReply) {
          await _feedback.deleteReply(
            mediaKey: widget.media.mediaKey,
            discussionId: comment.parentDiscussionId!,
            replyId: comment.id,
          );
        } else {
          await _feedback.deleteDiscussion(
            mediaKey: widget.media.mediaKey,
            discussionId: comment.id,
          );
        }
        if (mounted)
          _showMessage(
            isReply
                ? 'Balasan berhasil dihapus.'
                : 'Diskusi dan balasannya berhasil dihapus.',
          );
      } catch (e) {
        if (mounted) _showMessage('Gagal menghapus: ${friendlyError(e)}');
      }
    }

    Widget _feedbackError(String e) => Padding(
      padding: const EdgeInsets.all(18),
      child: Text(
        'Gagal memuat data: ${friendlyError(e)}',
        style: const TextStyle(color: Colors.redAccent),
      ),
    );
    Widget _emptyFeedback(String t) => Padding(
      padding: const EdgeInsets.all(18),
      child: Center(
        child: Text(
          t,
          textAlign: TextAlign.center,
          style: const TextStyle(color: mutedText),
        ),
      ),
    );

    Widget _reviewCard(_Review r) {
      final long = r.text.length > 220;
      final hidden = r.spoiler && !_revealedSpoilerIds.contains(r.id);
      final expanded = _expandedReviewIds.contains(r.id);

      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _avatar(
                    r.user,
                    uid: r.uid,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.user,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatDate(r.date),
                          style: const TextStyle(color: mutedText, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (r.score != null)
                    Container(
                      width: 46,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: borderColor),
                      ),
                      child: Text(
                        '${r.score}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  if (r.uid == _uid) ...[
                    const SizedBox(width: 4),
                    _ownerMenu(
                      onEdit: () => _editReview(r),
                      onDelete: () => _deleteReview(r),
                    ),
                  ] else if (_uid != null && r.uid.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    _reportMenu(
                      uid: r.uid,
                      username: r.user,
                      onReport: () => _report(
                        type: 'review',
                        targetId: r.id,
                        targetUid: r.uid,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),

              // ISI REVIEW (spoiler disembunyikan dulu)
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topLeft,
                child: hidden
                    ? Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Review ini mengandung spoiler.',
                              style: TextStyle(color: mutedText, fontSize: 14),
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                setState(() => _revealedSpoilerIds.add(r.id)),
                            child: const Text(
                              'Tampilkan',
                              style: TextStyle(color: lightBlue),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.text,
                            maxLines: expanded ? null : 4,
                            overflow: expanded
                                ? TextOverflow.visible
                                : TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: softText,
                              fontSize: 14,
                              height: 1.55,
                            ),
                          ),
                          if (long || r.spoiler)
                            Row(
                              children: [
                                if (long)
                                  TextButton(
                                    onPressed: () => setState(() {
                                      if (!_expandedReviewIds.add(r.id)) {
                                        _expandedReviewIds.remove(r.id);
                                      }
                                    }),
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: const Size(0, 30),
                                    ),
                                    child: Text(
                                      expanded ? 'Lebih sedikit' : 'Selengkapnya',
                                      style: const TextStyle(color: lightBlue),
                                    ),
                                  ),
                                if (long && r.spoiler) const SizedBox(width: 16),
                                if (r.spoiler)
                                  TextButton(
                                    onPressed: () => setState(
                                      () => _revealedSpoilerIds.remove(r.id),
                                    ),
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: const Size(0, 30),
                                    ),
                                    child: const Text(
                                      'Sembunyikan',
                                      style: TextStyle(color: lightBlue),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
              ),

              const SizedBox(height: 8),

              // HELPFUL
              TextButton(
                onPressed: () async {
                  final uid = _uid;
                  if (uid == null) {
                    _showMessage('Silakan login terlebih dahulu.');
                    return;
                  }
                  try {
                    await _feedback.toggleHelpful(
                      mediaKey: widget.media.mediaKey,
                      reviewId: r.id,
                      uid: uid,
                    );
                  } catch (e) {
                    _showMessage('Gagal memperbarui tanda Membantu: ${friendlyError(e)}');
                  }
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                ),
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 180),
                  style: TextStyle(
                    color: r.helpedByMe ? lightBlue : mutedText,
                    fontSize: 13,
                    fontWeight: r.helpedByMe ? FontWeight.w700 : FontWeight.w500,
                  ),
                  child: Text('Membantu (${r.helpful})'),
                ),
              ),
            ],
          ),
        ),
      );
    }


    Future<void> _postReply(_Comment c) async {
      final text = _replyController.text.trim();
      final user = FirebaseAuth.instance.currentUser;

      if (text.isEmpty) {
        _showMessage('Balasan tidak boleh kosong.');
        return;
      }

      if (user == null) {
        _showMessage('Silakan login terlebih dahulu.');
        return;
      }

      try {
        await _feedback.addReply(
          mediaKey: widget.media.mediaKey,
          discussionId: c.id,
          uid: user.uid,
          username: _username,
          text: text,
        );

        if (!mounted) return;

        setState(() {
          _replyController.clear();
          _replyingDiscussionId = null;
        });

        _showMessage('Balasan berhasil dikirim.');
      } catch (e) {
        if (mounted) {
          _showMessage('Gagal menyimpan balasan: ${friendlyError(e)}');
        }
      }
    }

    // ----------------------------------------------------------
    // TAB 4: DISCUSSION
    // ----------------------------------------------------------

    Widget _buildDiscussion() {
      return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _feedback.discussions(widget.media.mediaKey),
        builder: (context, snapshot) {
          if (snapshot.hasError) return _feedbackError(friendlyError(snapshot.error));
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final comments = snapshot.data!.docs.map((doc) {
            final d = doc.data();
            final ts = d['createdAt'];
            return _Comment(
              id: doc.id,
              uid: '${d['uid'] ?? ''}',
              user: '${d['username'] ?? 'Pengguna'}',
              text: '${d['text'] ?? ''}',
              date: ts is Timestamp ? ts.toDate() : DateTime.now(),
            );
          }).where((c) => _isVisible(c.uid, c.id)).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('Mulai diskusi'),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _commentController,
                      maxLines: 3,
                      cursorColor: Colors.white,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: _inputDecoration(
                        'Tulis komentar atau pertanyaan...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: _feedbackBusy ? null : _postComment,
                        style: FilledButton.styleFrom(
                          backgroundColor: blue,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Kirim'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (comments.isEmpty)
                _emptyFeedback('Belum ada diskusi. Mulai percakapan pertama!'),
              for (final c in comments)
                Reveal(key: ValueKey(c.id), child: _commentCard(c)),
            ],
          );
        },
      );
    }

    Future<void> _postComment() async {
      final text = _commentController.text.trim();
      final user = FirebaseAuth.instance.currentUser;

      if (text.isEmpty) {
        _showMessage('Komentar tidak boleh kosong.');
        return;
      }

      if (user == null) {
        _showMessage('Silakan login terlebih dahulu.');
        return;
      }

      setState(() => _feedbackBusy = true);

      try {
        await _feedback.addDiscussion(
          mediaKey: widget.media.mediaKey,
          uid: user.uid,
          username: _username,
          text: text,
        );

        if (!mounted) return;

        _commentController.clear();
        _showMessage('Diskusi berhasil dipublikasikan.');
      } catch (e) {
        if (mounted) {
          _showMessage('Gagal menyimpan diskusi: ${friendlyError(e)}');
        }
      } finally {
        if (mounted) {
          setState(() => _feedbackBusy = false);
        }
      }
    }
    
    Widget _commentCard(_Comment c) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _commentBody(c),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _feedback.replies(widget.media.mediaKey, c.id),
              builder: (context, snapshot) {
                final replyDocs =
                    (snapshot.data?.docs ??
                            const <QueryDocumentSnapshot<Map<String, dynamic>>>[])
                        .where(
                          (doc) => _isVisible('${doc.data()['uid'] ?? ''}', doc.id),
                        )
                        .toList();
                if (replyDocs.isEmpty) {
                  return const SizedBox.shrink();
                }

                return Container(
                  margin: const EdgeInsets.only(left: 18, top: 10),
                  padding: const EdgeInsets.only(left: 14),
                  decoration: const BoxDecoration(
                    border: Border(
                      left: BorderSide(color: borderColor, width: 2),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final doc in replyDocs)
                        Builder(
                          builder: (_) {
                            final d = doc.data();
                            final ts = d['createdAt'];

                            final reply = _Comment(
                              id: doc.id,
                              uid: '${d['uid'] ?? ''}',
                              user: '${d['username'] ?? 'Pengguna'}',
                              text: '${d['text'] ?? ''}',
                              date: ts is Timestamp
                                  ? ts.toDate()
                                  : DateTime.now(),
                              parentDiscussionId: c.id,
                            );

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _commentBody(reply, small: true),
                            );
                          },
                        ),
                    ],
                  ),
                );
              },
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () {
                  setState(() {
                    if (_replyingDiscussionId == c.id) {
                      _replyingDiscussionId = null;
                    } else {
                      _replyingDiscussionId = c.id;
                    }
                    _replyController.clear();
                  });
                },
                child: Text(
                  _replyingDiscussionId == c.id ? 'Batal' : 'Balas',
                  style: const TextStyle(
                    color: lightBlue,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
            if (_replyingDiscussionId == c.id)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _replyController,
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDecoration('Tulis balasan...'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => _postReply(c),
                    style: FilledButton.styleFrom(backgroundColor: blue),
                    child: const Text('Kirim'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
    
    Widget _commentBody(_Comment c, {bool small = false}) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _avatar(
            c.user,
            size: small ? 30 : 38,
            uid: c.uid,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.user,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: small ? 14 : 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatDate(c.date),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: mutedText,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (c.uid == _uid) ...[
                      const SizedBox(width: 4),
                      _ownerMenu(
                        onEdit: () => _editComment(c),
                        onDelete: () => _deleteComment(c),
                      ),
                    ] else if (_uid != null && c.uid.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      _reportMenu(
                        uid: c.uid,
                        username: c.user,
                        onReport: () => _report(
                          type: c.parentDiscussionId == null
                              ? 'discussion'
                              : 'reply',
                          targetId: c.id,
                          targetUid: c.uid,
                          discussionId: c.parentDiscussionId,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  c.text,
                  style: const TextStyle(
                    color: softText,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }


    final UserService _profileService = UserService();
    final Map<String, String?> _photoCache = {};
  }

class _EditTextDialog extends StatefulWidget {
  const _EditTextDialog({
    required this.title,
    required this.initialText,
    required this.decoration,
  });

  final String title;
  final String initialText;
  final InputDecoration decoration;

  @override
  State<_EditTextDialog> createState() => _EditTextDialogState();
}

class _EditTextDialogState extends State<_EditTextDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _MediaDetailPageState.panelColor,
      title: Text(widget.title, style: const TextStyle(color: Colors.white)),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 3,
        maxLines: 8,
        style: const TextStyle(color: Colors.white),
        decoration: widget.decoration,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          style: FilledButton.styleFrom(
            backgroundColor: _MediaDetailPageState.blue,
          ),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _UserPhotoAvatar extends StatefulWidget {
  const _UserPhotoAvatar({
    super.key,
    required this.uid,
    required this.size,
    required this.service,
    required this.cache,
    required this.fallback,
  });

  final String uid;
  final double size;
  final UserService service;
  final Map<String, String?> cache;
  final Widget fallback;

  @override
  State<_UserPhotoAvatar> createState() => _UserPhotoAvatarState();
}

class _UserPhotoAvatarState extends State<_UserPhotoAvatar> {
  StreamSubscription<String?>? _subscription;
  String? _url;

  @override
  void initState() {
    super.initState();
    _url = widget.cache[widget.uid];
    _listen();
  }

  @override
  void didUpdateWidget(covariant _UserPhotoAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _subscription?.cancel();
      _url = widget.cache[widget.uid];
      _listen();
    }
  }

  void _listen() {
    final uid = widget.uid;
    _subscription = widget.service.watchPublicPhotoUrl(uid).listen(
      (url) {
        widget.cache[uid] = url;
        if (mounted && uid == widget.uid) {
          setState(() => _url = url);
        }
      },
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final url = _url?.trim();
    if (url == null || url.isEmpty) return widget.fallback;

    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: url,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        placeholder: (_, _) => widget.fallback,
        errorWidget: (_, _, _) => widget.fallback,
      ),
    );
  }
}