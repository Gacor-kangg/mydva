part of '../profile_page.dart';

/// State dasar halaman profil: field, data, statistik, dan helper bersama.
///
/// Bagian-bagian halaman ada di mixin pada berkas terpisah dan memakai state
/// ini lewat `on _ProfileBase`.
abstract class _ProfileBase extends State<ProfilePage> {
  final UserService _userService = UserService();

  final MyListService _myListService = MyListService();

  User? _user;

  Map<String, dynamic> _profile = {};

  List<MyListEntry> _entries = [];

  bool _loadingProfile = true;

  // String? _profileError;
  Stream<List<MyListEntry>>? _myListStream;

  Future<void> _loadProfile() async {
    try {
      final data = await _userService.getCurrentProfile();
      if (!mounted) return;
      setState(() {
        _profile = data;
        _loadingProfile = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        // _profileError = error.toString();
        _loadingProfile = false;
      });
    }
  }

  _Stats _statsFor(String type) {
    final items = _entries.where((e) => _normalizeType(e.mediaType) == type);
    return _Stats(
      watching: items.where((e) => e.status == MyListStatus.watching).length,
      completed: items.where((e) => e.status == MyListStatus.completed).length,
      onHold: items.where((e) => e.status == MyListStatus.onHold).length,
      dropped: items.where((e) => e.status == MyListStatus.dropped).length,
      planToWatch: items
          .where((e) => e.status == MyListStatus.planToWatch)
          .length,
    );
  }

  String _normalizeType(String type) {
    final value = type.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    if (value == 'film' || value == 'movie') return 'Film';
    if (value == 'anime') return 'Anime';
    if (value == 'jdrama') return 'J-Drama';
    if (value == 'kdrama') return 'K-Drama';
    if (value == 'series' || value == 'tv') return 'Series';
    return type;
  }

  _Stats get _film => _statsFor('Film');

  _Stats get _series => _statsFor('Series');

  _Stats get _anime => _statsFor('Anime');

  _Stats get _jDrama => _statsFor('J-Drama');

  _Stats get _kDrama => _statsFor('K-Drama');

  String _joinedDate() {
    final created = _user?.metadata.creationTime;
    if (created == null) return 'Tidak diketahui';
    return '${created.day} ${_month(created.month)} ${created.year}';
  }

  String _month(int month) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ][month - 1];

  String get _username {
    final name = (_profile['username'] ?? _user?.displayName ?? '')
        .toString()
        .trim();
    if (name.isNotEmpty) return name;
    final email = _user?.email;
    return email != null && email.contains('@')
        ? email.split('@').first
        : 'Pengguna MYDVA';
  }

  Widget _sectionCard({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panelColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              color: mutedText,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  void _openScoreDistribution(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ScoreDistributionPage()),
    );
  }

  void _openMyListHistory(BuildContext context, [String? type]) {
    final title = type == null ? 'Riwayat My List' : 'Riwayat $type';
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MyListHistoryPage(mediaType: type, pageTitle: title),
      ),
    );
  }

  Widget _sectionHeader(String title, String link, {VoidCallback? onTap}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const Spacer(),
        TextButton(
          onPressed: onTap,
          child: Text(
            link,
            style: const TextStyle(color: lightBlue, fontSize: 14),
          ),
        ),
      ],
    );
  }

  /// Membuat model detail dari metadata yang sudah tersimpan di Firestore.
  /// Dengan demikian Recent Activity tidak bergantung pada katalog lokal.
  MediaModel _mediaFromMyListEntry(MyListEntry entry) {
    return MediaModel(
      title: entry.title,
      imageUrl: entry.imageUrl,
      genre: entry.mediaType,
      releaseYear: entry.releaseYear,
      externalId: entry.externalId,
      mediaType: entry.mediaType,
      source: entry.source,
    );
  }
}
