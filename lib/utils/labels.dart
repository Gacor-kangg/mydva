import '../models/my_list_entry.dart';

/// Label tampilan berbahasa Indonesia.
///
/// Nilai aslinya (mis. status "Watching" yang tersimpan di Firestore, atau
/// kunci sort "Popular") tetap dipakai untuk data dan logika. Kelas ini hanya
/// menerjemahkan teks yang dilihat pengguna.
class Labels {
  const Labels._();

  /// Status My List.
  static String status(String value) {
    switch (value) {
      case MyListStatus.watching:
        return 'Sedang Ditonton';
      case MyListStatus.completed:
        return 'Selesai';
      case MyListStatus.onHold:
        return 'Ditunda';
      case MyListStatus.dropped:
        return 'Dihentikan';
      case MyListStatus.planToWatch:
        return 'Rencana Tonton';
      default:
        return value;
    }
  }

  /// Pilihan urutan pada media list dan review.
  static String sort(String value) {
    switch (value) {
      case 'Popular':
        return 'Terpopuler';
      case 'Top Rated':
        return 'Rating Tertinggi';
      case 'Newest':
        return 'Terbaru';
      case 'Oldest':
        return 'Terlama';
      case 'Most Helpful':
        return 'Paling Membantu';
      default:
        return value;
    }
  }

  /// Label baris "Information" pada halaman detail (kunci dari API tetap Inggris).
  static String infoLabel(String key) {
    switch (key) {
      case 'Type':
        return 'Tipe';
      case 'Year':
        return 'Tahun';
      case 'Episodes':
        return 'Episode';
      case 'Seasons':
        return 'Musim';
      case 'Aired':
        return 'Tayang';
      case 'Duration':
        return 'Durasi';
      case 'Genres':
        return 'Genre';
      case 'Production Companies':
        return 'Perusahaan Produksi';
      case 'Networks':
        return 'Jaringan';
      case 'Original Language':
        return 'Bahasa Asli';
      case 'Adult':
        return 'Dewasa';
      case 'Premiered':
        return 'Perdana';
      case 'Next Episode':
        return 'Episode Berikutnya';
      case 'Source':
        return 'Sumber';
      case 'Themes':
        return 'Tema';
      case 'Studios':
        return 'Studio';
      default:
        return key;
    }
  }

  /// Status tayang dari API (TMDB, AniList, Kitsu) ke bahasa Indonesia.
  static String airStatus(String value) {
    switch (value.trim().toLowerCase().replaceAll('_', ' ')) {
      case 'returning series':
      case 'releasing':
      case 'current':
      case 'ongoing':
        return 'Sedang tayang';
      case 'ended':
      case 'finished':
        return 'Selesai tayang';
      case 'canceled':
      case 'cancelled':
        return 'Dibatalkan';
      case 'released':
        return 'Sudah rilis';
      case 'in production':
        return 'Dalam produksi';
      case 'post production':
        return 'Pascaproduksi';
      case 'planned':
        return 'Direncanakan';
      case 'rumored':
        return 'Rumor';
      case 'not yet released':
      case 'upcoming':
      case 'unreleased':
      case 'tba':
        return 'Belum rilis';
      case 'hiatus':
        return 'Hiatus';
      default:
        return value;
    }
  }

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  /// Nama bulan singkat (1-12) dalam bahasa Indonesia.
  static String month(int month) => _months[month - 1];

  /// Tanggal bergaya Indonesia, mis. "9 Des 2026".
  static String date(DateTime date) =>
      '${date.day} ${month(date.month)} ${date.year}';
}
