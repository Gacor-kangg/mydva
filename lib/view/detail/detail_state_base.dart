part of '../media_detail_page.dart';

/// State dasar halaman detail: seluruh field, getter, dan helper bersama.
///
/// Bagian-bagian halaman (hero, ringkasan, review, diskusi) ada di mixin pada
/// berkas terpisah dan memakai state ini lewat `on _DetailStateBase`.
abstract class _DetailStateBase extends State<MediaDetailPage> {
  final TextEditingController _replyController = TextEditingController();

  String? _replyingDiscussionId;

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

  // ----------------------------------------------------------
  // DATABASE: My List dan username
  // ----------------------------------------------------------

  /// Menutup keyboard. Dipakai sebagai `onTapOutside` pada kolom teks: di
  /// Android, mengetuk di luar kolom teks tidak melepas fokus secara otomatis.
  void _dismissKeyboard([Object? _]) =>
      FocusManager.instance.primaryFocus?.unfocus();

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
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

  /// False bila konten berasal dari pengguna yang diblokir atau sudah dilaporkan.
  bool _isVisible(String authorUid, String contentId) =>
      !_blockedUids.contains(authorUid) && !_hiddenIds.contains(contentId);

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

  Widget _avatar(String name, {double size = 38, String? uid}) {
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

  final UserService _profileService = UserService();

  final Map<String, String?> _photoCache = {};
}