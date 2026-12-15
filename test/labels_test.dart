import 'package:flutter_test/flutter_test.dart';
import 'package:flutterproject/models/my_list_entry.dart';
import 'package:flutterproject/utils/labels.dart';

void main() {
  group('Labels.status', () {
    test('menerjemahkan lima status My List', () {
      expect(Labels.status(MyListStatus.watching), 'Sedang Ditonton');
      expect(Labels.status(MyListStatus.completed), 'Selesai');
      expect(Labels.status(MyListStatus.onHold), 'Ditunda');
      expect(Labels.status(MyListStatus.dropped), 'Dihentikan');
      expect(Labels.status(MyListStatus.planToWatch), 'Rencana Tonton');
    });

    test('nilai yang disimpan di database tidak berubah', () {
      // Nilai ini tersimpan di Firestore dan dipakai statistik. Jangan diubah.
      expect(MyListStatus.watching, 'Watching');
      expect(MyListStatus.completed, 'Completed');
      expect(MyListStatus.onHold, 'On-Hold');
      expect(MyListStatus.dropped, 'Dropped');
      expect(MyListStatus.planToWatch, 'Plan to Watch');
    });

    test('status tak dikenal dikembalikan apa adanya', () {
      expect(Labels.status('Sesuatu'), 'Sesuatu');
    });
  });

  group('Labels.sort', () {
    test('menerjemahkan pilihan urutan', () {
      expect(Labels.sort('Popular'), 'Terpopuler');
      expect(Labels.sort('Top Rated'), 'Rating Tertinggi');
      expect(Labels.sort('Newest'), 'Terbaru');
      expect(Labels.sort('Oldest'), 'Terlama');
      expect(Labels.sort('Most Helpful'), 'Paling Membantu');
    });

    test('A-Z dan nilai tak dikenal tetap', () {
      expect(Labels.sort('A-Z'), 'A-Z');
      expect(Labels.sort('Lainnya'), 'Lainnya');
    });
  });

  group('Labels.infoLabel', () {
    test('menerjemahkan label informasi', () {
      expect(Labels.infoLabel('Type'), 'Tipe');
      expect(Labels.infoLabel('Episodes'), 'Episode');
      expect(Labels.infoLabel('Next Episode'), 'Episode Berikutnya');
      expect(Labels.infoLabel('Production Companies'), 'Perusahaan Produksi');
      expect(Labels.infoLabel('Studios'), 'Studio');
    });

    test('kunci tak dikenal dikembalikan apa adanya', () {
      expect(Labels.infoLabel('Rating'), 'Rating');
    });
  });

  group('Labels.airStatus', () {
    test('status TMDB', () {
      expect(Labels.airStatus('Returning Series'), 'Sedang tayang');
      expect(Labels.airStatus('Ended'), 'Selesai tayang');
      expect(Labels.airStatus('Canceled'), 'Dibatalkan');
      expect(Labels.airStatus('In Production'), 'Dalam produksi');
    });

    test('status AniList (huruf besar dan garis bawah)', () {
      expect(Labels.airStatus('RELEASING'), 'Sedang tayang');
      expect(Labels.airStatus('FINISHED'), 'Selesai tayang');
      expect(Labels.airStatus('NOT_YET_RELEASED'), 'Belum rilis');
      expect(Labels.airStatus('HIATUS'), 'Hiatus');
    });

    test('status Kitsu', () {
      expect(Labels.airStatus('current'), 'Sedang tayang');
      expect(Labels.airStatus('finished'), 'Selesai tayang');
      expect(Labels.airStatus('upcoming'), 'Belum rilis');
    });

    test('status tak dikenal dikembalikan apa adanya', () {
      expect(Labels.airStatus('Entah'), 'Entah');
    });
  });

  group('Labels tanggal', () {
    test('nama bulan singkat Indonesia', () {
      expect(Labels.month(1), 'Jan');
      expect(Labels.month(5), 'Mei');
      expect(Labels.month(8), 'Agu');
      expect(Labels.month(10), 'Okt');
      expect(Labels.month(12), 'Des');
    });

    test('date berurutan hari-bulan-tahun', () {
      expect(Labels.date(DateTime(2026, 12, 9)), '9 Des 2026');
      expect(Labels.date(DateTime(2027, 5, 21)), '21 Mei 2027');
    });
  });
}
