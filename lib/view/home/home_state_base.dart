part of '../home_page.dart';

/// State dasar halaman home: field, data, dan helper bersama.
///
/// Bagian-bagian halaman ada di mixin pada berkas terpisah dan memakai state
/// ini lewat `on _HomeBase`.
abstract class _HomeBase extends State<HomePage> {
  // Data Home seluruhnya dimuat melalui API menggunakan MediaRepository.
  late final TmdbService _tmdbService;

  late final AnilistService _anilistService;

  late final KitsuService _kitsuService;

  late final MediaRepository _repository;

  final Map<String, List<MediaModel>> _homeData = {
    'Film': [],
    'Series': [],
    'Anime': [],
    'J-Drama': [],
    'K-Drama': [],
  };

  final Map<String, String?> _homeErrors = {
    'Film': null,
    'Series': null,
    'Anime': null,
    'J-Drama': null,
    'K-Drama': null,
  };

  // Judul yang tayang pada musim ini (Anime, J-Drama, K-Drama). Dipakai untuk
  // bagian "Terbaru"; bila kosong, bagian itu memakai data populer sebagai cadangan.
  final Map<String, List<MediaModel>> _seasonData = {
    'Anime': [],
    'J-Drama': [],
    'K-Drama': [],
  };

  bool _isLoading = true;

  // True bila perangkat benar-benar tidak punya akses internet.
  bool _offline = false;

  // True bila data yang tampil berasal dari cache karena perangkat offline.
  bool _showingCached = false;

  StreamSubscription<InternetStatus>? _connectionSub;

  final Stream<String?> _photoStream = UserService().watchPhotoUrl();

  final ScrollController _scrollController = ScrollController();

  final Map<String, GlobalKey> _sectionKeys = {};

  final ValueNotifier<double> _headerOpacity = ValueNotifier<double>(0);

  List<MediaModel> _heroItems = [];

  final PageController _heroController = PageController();

  Timer? _heroTimer;

  int _heroIndex = 0;

  List<MediaModel> _newestFirst(List<MediaModel> items) {
    final sorted = List<MediaModel>.from(items);
    sorted.sort((a, b) => (b.releaseYear ?? 0).compareTo(a.releaseYear ?? 0));
    return sorted;
  }

  /// Urutkan berdasarkan skor tertinggi (skor sama -> jumlah vote terbanyak).
  List<MediaModel> _topRated(List<MediaModel> items) {
    final sorted = List<MediaModel>.from(items);
    sorted.sort((a, b) {
      final byScore = b.score10.compareTo(a.score10);
      if (byScore != 0) return byScore;
      return (b.voteCount ?? 0).compareTo(a.voteCount ?? 0);
    });
    return sorted;
  }

  /// Bagian "Terbaru": judul yang tayang musim ini (urutan terbaru dari API).
  /// Jika daftar musim ini kosong, pakai data populer diurutkan tahun rilis.
  List<MediaModel> _newestThisSeason(String type) {
    final seasonal = _seasonData[type] ?? [];
    if (seasonal.isNotEmpty) return seasonal.take(_newestLimit).toList();
    return _newestFirst(_homeData[type] ?? []).take(_newestLimit).toList();
  }

  bool get _allCategoriesFailed =>
      !_isLoading && _homeData.values.every((items) => items.isEmpty);

  GlobalKey _keyFor(String title) =>
      _sectionKeys.putIfAbsent(title, () => GlobalKey());

  double _headerTotal() => MediaQuery.of(context).padding.top + _headerHeight;

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeInOutCubic,
    );
  }

  void _openList(String type) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => MediaListPage(initialType: type)),
    );
  }

  void _openDetail(MediaModel item) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => MediaDetailPage(media: item)),
    );
  }

  /// Membersihkan tag HTML sederhana (deskripsi dari API kadang berisi <br>).
  String _cleanOverview(String? raw) {
    if (raw == null) return '';
    return raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
