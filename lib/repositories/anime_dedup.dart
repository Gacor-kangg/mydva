import '../models/media_model.dart';

/// Aturan bersama untuk membuang judul TMDB/Kitsu yang sama dengan hasil
/// AniList. AniList adalah sumber utama untuk anime.
///
/// Pencocokan memakai SEMUA judul tiap item (judul utama + romaji, english,
/// native, judul asli, sinonim) sehingga "Attack on Titan", "Shingeki no
/// Kyojin" dan "進撃の巨人" dikenali sebagai judul yang sama.
class AnimeDedup {
  const AnimeDedup._();

  static const String _from =
      'àáâãäåāăąçćčďèéêëēĕėęěìíîïīĭįıñńňòóôõöøōŏőŕřśšşťùúûüūŭůűųýÿźżž';
  static const String _to =
      'aaaaaaaaacccdeeeeeeeeeiiiiiiiinnnooooooooorrssstuuuuuuuuuyyzzz';

  static final RegExp _nonWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

  static bool isAniList(MediaModel item) =>
      item.source.toLowerCase() == 'anilist';

  /// Huruf kecil, aksen dibuang (é -> e), varian romaji disamakan
  /// (ou/oo -> o, uu -> u). Aksara non-Latin (Jepang, Korea, dll.) dipertahankan.
  static String _fold(String text) {
    final lower = text.toLowerCase();
    final buffer = StringBuffer();
    for (final unit in lower.runes) {
      final ch = String.fromCharCode(unit);
      final i = _from.indexOf(ch);
      buffer.write(i >= 0 ? _to[i] : ch);
    }
    return buffer.toString().replaceAll('ou', 'o').replaceAll('oo', 'o').replaceAll('uu', 'u');
  }

  /// Judul ternormalisasi tanpa spasi/tanda baca, untuk perbandingan persis.
  static String normalizeTitle(String title) =>
      _fold(title).replaceAll(_nonWord, '');

  static Set<String> _tokens(String title) => _fold(title)
      .split(_nonWord)
      .where((t) => t.isNotEmpty)
      .toSet();

  static List<String> _titlesOf(MediaModel item) =>
      [item.title, ...item.alternativeTitles];

  /// Indeks semua judul dari hasil AniList.
  static AnimeIndex buildIndex(Iterable<MediaModel> items) {
    final entries = <_Entry>[];
    for (final item in items) {
      if (!isAniList(item)) continue;
      entries.add(_Entry.of(item));
    }
    return AnimeIndex._(entries);
  }

  /// True bila [item] adalah judul yang sama dengan salah satu hasil AniList.
  ///
  /// 1. Judul sama persis (setelah normalisasi) pada salah satu varian judul.
  ///    Jika kedua tahun diketahui, selisihnya harus <= 1.
  /// 2. Pencocokan longgar untuk judul yang beda panjang (mis. film anime):
  ///    kata-kata judul yang lebih pendek (minimal 2 kata) seluruhnya ada di
  ///    judul yang lebih panjang DAN tahun rilis sama persis.
  ///
  /// Tahun dipakai supaya adaptasi live-action/remake berjudul mirip tidak
  /// ikut terbuang.
  static bool matches(MediaModel item, AnimeIndex index) {
    if (index.isEmpty) return false;
    final candidate = _Entry.of(item);
    final year = item.releaseYear;

    for (final entry in index._entries) {
      final other = entry.year;

      // 1. judul persis
      if (entry.keys.intersection(candidate.keys).isNotEmpty) {
        if (year == null || other == null || (other - year).abs() <= 1) {
          return true;
        }
      }

      // 2. pencocokan longgar (wajib tahun sama)
      if (year != null && other != null && year == other) {
        for (final a in candidate.tokenSets) {
          for (final b in entry.tokenSets) {
            if (_containsAll(a, b)) return true;
          }
        }
      }
    }
    return false;
  }

  static bool _containsAll(Set<String> a, Set<String> b) {
    final shorter = a.length <= b.length ? a : b;
    final longer = identical(shorter, a) ? b : a;
    if (shorter.length < 2) return false;
    return shorter.every(longer.contains);
  }

  /// Buang dari [items] semua judul yang sudah ada di [anilist].
  static List<MediaModel> withoutDuplicates(
    List<MediaModel> items,
    Iterable<MediaModel> anilist,
  ) {
    final index = buildIndex(anilist);
    if (index.isEmpty) return items;
    return items.where((item) => !matches(item, index)).toList();
  }
}

class AnimeIndex {
  AnimeIndex._(this._entries);
  final List<_Entry> _entries;

  bool get isEmpty => _entries.isEmpty;
}

class _Entry {
  _Entry(this.keys, this.tokenSets, this.year);

  final Set<String> keys;
  final List<Set<String>> tokenSets;
  final int? year;

  factory _Entry.of(MediaModel item) {
    final keys = <String>{};
    final tokenSets = <Set<String>>[];
    for (final title in AnimeDedup._titlesOf(item)) {
      final key = AnimeDedup.normalizeTitle(title);
      if (key.length >= 2) keys.add(key);
      final tokens = AnimeDedup._tokens(title);
      if (tokens.isNotEmpty) tokenSets.add(tokens);
    }
    return _Entry(keys, tokenSets, item.releaseYear);
  }
}