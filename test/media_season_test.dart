import 'package:flutter_test/flutter_test.dart';
import 'package:flutterproject/models/media_season.dart';

void main() {
  group('MediaSeason.current', () {
    MediaSeason at(int year, int month, int day) =>
        MediaSeason.current(DateTime(year, month, day));

    test('Januari-Maret adalah Winter', () {
      expect(at(2027, 1, 1).name, SeasonName.winter);
      expect(at(2027, 3, 31).name, SeasonName.winter);
    });

    test('April-Juni adalah Spring', () {
      expect(at(2027, 4, 1).name, SeasonName.spring);
      expect(at(2027, 6, 30).name, SeasonName.spring);
    });

    test('Juli-September adalah Summer', () {
      expect(at(2026, 7, 1).name, SeasonName.summer);
      expect(at(2026, 9, 30).name, SeasonName.summer);
    });

    test('Oktober-Desember adalah Fall', () {
      expect(at(2026, 10, 1).name, SeasonName.fall);
      expect(at(2026, 12, 8).name, SeasonName.fall);
      expect(at(2026, 12, 31).name, SeasonName.fall);
    });

    test('tahun musim mengikuti tahun tanggalnya', () {
      expect(at(2026, 12, 8).year, 2026);
      expect(at(2027, 1, 3).year, 2027);
    });
  });

  group('MediaSeason properti', () {
    test('anilistName berupa huruf besar', () {
      expect(const MediaSeason(SeasonName.winter, 2027).anilistName, 'WINTER');
      expect(const MediaSeason(SeasonName.fall, 2026).anilistName, 'FALL');
    });

    test('label berformat "Nama Tahun"', () {
      expect(const MediaSeason(SeasonName.fall, 2026).label, 'Fall 2026');
      expect(const MediaSeason(SeasonName.spring, 2027).label, 'Spring 2027');
    });

    test('rentang tanggal tiap musim', () {
      const winter = MediaSeason(SeasonName.winter, 2027);
      expect(winter.start, DateTime(2027, 1, 1));
      expect(winter.end, DateTime(2027, 3, 31));

      const spring = MediaSeason(SeasonName.spring, 2027);
      expect(spring.start, DateTime(2027, 4, 1));
      expect(spring.end, DateTime(2027, 6, 30));

      const summer = MediaSeason(SeasonName.summer, 2026);
      expect(summer.start, DateTime(2026, 7, 1));
      expect(summer.end, DateTime(2026, 9, 30));

      const fall = MediaSeason(SeasonName.fall, 2026);
      expect(fall.start, DateTime(2026, 10, 1));
      expect(fall.end, DateTime(2026, 12, 31));
    });

    test('isoDate memberi format yyyy-MM-dd dengan nol di depan', () {
      expect(MediaSeason.isoDate(DateTime(2026, 3, 5)), '2026-03-05');
      expect(MediaSeason.isoDate(DateTime(2026, 12, 31)), '2026-12-31');
    });
  });
}
