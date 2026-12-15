import 'package:flutter_test/flutter_test.dart';
import 'package:flutterproject/models/media_model.dart';

void main() {
  group('MediaModel.score10', () {
    test('skala 10 dipakai apa adanya', () {
      final m = MediaModel(
        title: 'x',
        imageUrl: '',
        rating: 7.5,
        ratingScale: 10,
      );
      expect(m.score10, 7.5);
    });

    test('skala 100 dibagi 10', () {
      final m = MediaModel(
        title: 'x',
        imageUrl: '',
        rating: 87,
        ratingScale: 100,
      );
      expect(m.score10, closeTo(8.7, 0.0001));
    });

    test('skala tidak diketahui dianggap 10', () {
      final m = MediaModel(title: 'x', imageUrl: '', rating: 6.0);
      expect(m.score10, 6.0);
    });

    test('tanpa skor bernilai -1', () {
      expect(MediaModel(title: 'x', imageUrl: '').score10, -1);
    });
  });

  group('MediaModel.mediaKey', () {
    test('format sumber_jenis_id', () {
      expect(
        MediaModel(
          title: 'Fight Club',
          imageUrl: '',
          externalId: '550',
          mediaType: 'Film',
          source: 'TMDB',
        ).mediaKey,
        'tmdb_movie_550',
      );
      expect(
        MediaModel(
          title: 'X',
          imageUrl: '',
          externalId: '21',
          mediaType: 'Anime',
          source: 'AniList',
        ).mediaKey,
        'anilist_anime_21',
      );
    });

    test('id film dan series yang sama tidak bertabrakan', () {
      final film = MediaModel(
        title: 'A',
        imageUrl: '',
        externalId: '1',
        mediaType: 'Film',
      );
      final series = MediaModel(
        title: 'A',
        imageUrl: '',
        externalId: '1',
        mediaType: 'Series',
      );
      expect(film.mediaKey, isNot(series.mediaKey));
    });

    test('tanpa id memakai slug judul dan tahun', () {
      final m = MediaModel(
        title: 'Judul Baru!',
        imageUrl: '',
        releaseYear: 2026,
      );
      expect(m.mediaKey, 'tmdb_movie_judul-baru-2026');
    });
  });

  group('MediaModel.fromAniList', () {
    final json = <String, dynamic>{
      'id': 16498,
      'title': {
        'romaji': 'Shingeki no Kyojin',
        'english': 'Attack on Titan',
        'native': '進撃の巨人',
      },
      'synonyms': ['AoT', 'Attack on Titan'],
      'coverImage': {'large': 'https://example.test/cover.jpg'},
      'startDate': {'year': 2013},
      'averageScore': 85,
      'genres': ['Action', 'Drama'],
      'stats': {
        'scoreDistribution': [
          {'score': 10, 'amount': 100},
          {'score': 20, 'amount': 50},
        ],
      },
    };

    test('judul utama memakai english', () {
      final m = MediaModel.fromAniList(json);
      expect(m.title, 'Attack on Titan');
      expect(m.source, 'AniList');
      expect(m.mediaType, 'Anime');
      expect(m.releaseYear, 2013);
    });

    test('judul lain disimpan tanpa duplikat judul utama', () {
      final m = MediaModel.fromAniList(json);
      expect(
        m.alternativeTitles,
        containsAll(['Shingeki no Kyojin', '進撃の巨人', 'AoT']),
      );
      expect(m.alternativeTitles, isNot(contains('Attack on Titan')));
    });

    test('skor skala 100 dan jumlah vote dari sebaran skor', () {
      final m = MediaModel.fromAniList(json);
      expect(m.rating, 85);
      expect(m.ratingScale, 100);
      expect(m.voteCount, 150);
      expect(m.score10, closeTo(8.5, 0.0001));
    });

    test('tanpa english, romaji menjadi judul utama', () {
      final m = MediaModel.fromAniList({
        'id': 1,
        'title': {'romaji': 'Only Romaji', 'native': 'ネイティブ'},
      });
      expect(m.title, 'Only Romaji');
      expect(m.alternativeTitles, ['ネイティブ']);
    });

    test('data minimal tidak melempar error', () {
      final m = MediaModel.fromAniList({'id': 2});
      expect(m.title, 'Untitled');
      expect(m.voteCount, 0);
      expect(m.rating, isNull);
    });
  });

  group('MediaModel.fromTmdb', () {
    test('film: judul asli menjadi judul alternatif', () {
      final m = MediaModel.fromTmdb(
        {
          'id': 129,
          'title': 'Spirited Away',
          'original_title': '千と千尋の神隠し',
          'release_date': '2001-07-20',
          'poster_path': '/a.jpg',
          'vote_average': 8.5,
          'vote_count': 15000,
        },
        mediaType: 'Film',
      );

      expect(m.title, 'Spirited Away');
      expect(m.alternativeTitles, ['千と千尋の神隠し']);
      expect(m.releaseYear, 2001);
      expect(m.imageUrl, 'https://image.tmdb.org/t/p/w500/a.jpg');
      expect(m.ratingScale, 10);
      expect(m.voteCount, 15000);
    });

    test('series memakai name dan first_air_date', () {
      final m = MediaModel.fromTmdb(
        {
          'id': 1,
          'name': 'Dark',
          'original_name': 'Dark',
          'first_air_date': '2017-12-01',
        },
        mediaType: 'Series',
      );

      expect(m.title, 'Dark');
      expect(m.alternativeTitles, isEmpty);
      expect(m.releaseYear, 2017);
      expect(m.imageUrl, '');
    });
  });

  group('jumlah vote', () {
    test('parseAniListVoteCount menjumlahkan amount', () {
      expect(
        MediaModel.parseAniListVoteCount({
          'scoreDistribution': [
            {'score': 10, 'amount': 3},
            {'score': 20, 'amount': 4},
          ],
        }),
        7,
      );
    });

    test('parseAniListVoteCount abaikan data rusak', () {
      expect(MediaModel.parseAniListVoteCount(null), 0);
      expect(MediaModel.parseAniListVoteCount({'scoreDistribution': 'x'}), 0);
      expect(
        MediaModel.parseAniListVoteCount({
          'scoreDistribution': [
            'bukan-map',
            {'amount': 5},
            {'amount': 'x'},
          ],
        }),
        5,
      );
    });

    test('parseKitsuVoteCount menerima angka dan string', () {
      expect(
        MediaModel.parseKitsuVoteCount({'2': '10', '3': 5, '4': 'x'}),
        15,
      );
    });

    test('parseKitsuVoteCount selain Map bernilai 0', () {
      expect(MediaModel.parseKitsuVoteCount(null), 0);
      expect(MediaModel.parseKitsuVoteCount('x'), 0);
    });
  });
}
