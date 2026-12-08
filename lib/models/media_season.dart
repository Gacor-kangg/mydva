/// Musim tayang (Winter/Spring/Summer/Fall) berdasarkan kuartal kalender.
///
/// Winter: Jan-Mar, Spring: Apr-Jun, Summer: Jul-Sep, Fall: Okt-Des.
/// Dipakai untuk menampilkan judul "terbaru pada musim ini" pada jenis media
/// yang tayang per musim (Anime, J-Drama, K-Drama).
enum SeasonName { winter, spring, summer, fall }

class MediaSeason {
  const MediaSeason(this.name, this.year);

  final SeasonName name;
  final int year;

  /// Musim yang sedang berjalan pada [now] (default: sekarang).
  factory MediaSeason.current([DateTime? now]) {
    final date = now ?? DateTime.now();
    final month = date.month;
    final name = month <= 3
        ? SeasonName.winter
        : month <= 6
            ? SeasonName.spring
            : month <= 9
                ? SeasonName.summer
                : SeasonName.fall;
    return MediaSeason(name, date.year);
  }

  /// Nilai enum `MediaSeason` pada AniList: WINTER, SPRING, SUMMER, FALL.
  String get anilistName => name.name.toUpperCase();

  int get _firstMonth => switch (name) {
        SeasonName.winter => 1,
        SeasonName.spring => 4,
        SeasonName.summer => 7,
        SeasonName.fall => 10,
      };

  /// Hari pertama musim.
  DateTime get start => DateTime(year, _firstMonth, 1);

  /// Hari terakhir musim.
  DateTime get end => DateTime(year, _firstMonth + 3, 0);

  /// Contoh: "Fall 2026".
  String get label {
    final text = name.name;
    return '${text[0].toUpperCase()}${text.substring(1)} $year';
  }

  static String isoDate(DateTime date) => date.toIso8601String().substring(0, 10);
}
