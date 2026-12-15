import 'package:flutter_test/flutter_test.dart';
import 'package:flutterproject/models/media_model.dart';
import 'package:flutterproject/repositories/anime_dedup.dart';

MediaModel _item(
  String title, {
  int? year,
  String source = 'TMDB',
  String mediaType = 'Series',
  List<String> alt = const [],
}) {
  return MediaModel(
    title: title,
    imageUrl: '',
    releaseYear: year,
    source: source,
    mediaType: mediaType,
    alternativeTitles: alt,
  );
}

void main() {
  // Hasil AniList yang menjadi acuan.
  final anilist = [
    _item(
      'Attack on Titan',
      year: 2013,
      source: 'AniList',
      mediaType: 'Anime',
      alt: ['Shingeki no Kyojin', '進撃の巨人'],
    ),
    _item(
      'Demon Slayer: Kimetsu no Yaiba - The Movie: Mugen Train',
      year: 2020,
      source: 'AniList',
      mediaType: 'Anime',
      alt: ['Kimetsu no Yaiba Movie: Mugen Ressha-hen', '劇場版 鬼滅の刃 無限列車編'],
    ),
    _item(
      'Death Note',
      year: 2006,
      source: 'AniList',
      mediaType: 'Anime',
      alt: ['デスノート'],
    ),
    _item('One Piece', year: 1999, source: 'AniList', mediaType: 'Anime'),
    _item('Pokemon', year: 1997, source: 'AniList', mediaType: 'Anime'),
  ];
  final index = AnimeDedup.buildIndex(anilist);

  bool dup(MediaModel item) => AnimeDedup.matches(item, index);

  group('AnimeDedup.normalizeTitle', () {
    test('huruf kecil tanpa tanda baca dan spasi', () {
      expect(AnimeDedup.normalizeTitle('Re:Zero!'), 'rezero');
      expect(AnimeDedup.normalizeTitle('Attack on Titan'), 'attackontitan');
    });

    test('aksen dibuang', () {
      expect(AnimeDedup.normalizeTitle('Pokémon'), 'pokemon');
      expect(AnimeDedup.normalizeTitle('Kyōjin'), 'kyojin');
    });

    test('varian romaji disamakan', () {
      expect(
        AnimeDedup.normalizeTitle('Shingeki no Kyoujin'),
        AnimeDedup.normalizeTitle('Shingeki no Kyojin'),
      );
    });

    test('aksara non-Latin dipertahankan', () {
      expect(AnimeDedup.normalizeTitle('進撃の巨人'), '進撃の巨人');
    });

    test('string kosong tetap kosong', () {
      expect(AnimeDedup.normalizeTitle(''), '');
    });
  });

  group('AnimeDedup.isAniList', () {
    test('mengenali sumber tanpa memandang huruf besar', () {
      expect(AnimeDedup.isAniList(_item('x', source: 'AniList')), isTrue);
      expect(AnimeDedup.isAniList(_item('x', source: 'anilist')), isTrue);
      expect(AnimeDedup.isAniList(_item('x', source: 'Kitsu')), isFalse);
      expect(AnimeDedup.isAniList(_item('x', source: 'TMDB')), isFalse);
    });
  });

  group('AnimeDedup.matches (dianggap duplikat)', () {
    test('judul sama dan tahun sama', () {
      expect(dup(_item('Attack on Titan', year: 2013)), isTrue);
    });

    test('judul romaji dari Kitsu', () {
      expect(
        dup(_item('Shingeki no Kyojin', year: 2013, source: 'Kitsu')),
        isTrue,
      );
    });

    test('varian romaji (ou/o)', () {
      expect(dup(_item('Shingeki no Kyoujin', year: 2013)), isTrue);
    });

    test('judul asli berhuruf Jepang dari TMDB', () {
      expect(dup(_item('進撃の巨人', year: 2013)), isTrue);
    });

    test('aksen berbeda', () {
      expect(dup(_item('Pokémon', year: 1997)), isTrue);
    });

    test('selisih tahun 1 masih dianggap sama', () {
      expect(dup(_item('Attack on Titan', year: 2014)), isTrue);
    });

    test('tahun tidak diketahui dianggap cocok', () {
      expect(dup(_item('Attack on Titan')), isTrue);
    });

    test('film anime berjudul lebih pendek, tahun sama', () {
      expect(
        dup(
          _item(
            'Demon Slayer: Mugen Train',
            year: 2020,
            mediaType: 'Film',
          ),
        ),
        isTrue,
      );
    });

    test('anime TV di TMDB', () {
      expect(dup(_item('One Piece', year: 1999)), isTrue);
    });
  });

  group('AnimeDedup.matches (bukan duplikat)', () {
    test('adaptasi live-action dengan tahun berbeda jauh', () {
      expect(dup(_item('Death Note', year: 2017, mediaType: 'Film')), isFalse);
      expect(dup(_item('Death Note', year: 2015, mediaType: 'J-Drama')), isFalse);
      expect(dup(_item('One Piece', year: 2023)), isFalse);
    });

    test('judul yang hanya mirip dengan tahun selisih 1', () {
      // Pencocokan longgar mewajibkan tahun SAMA PERSIS.
      expect(dup(_item('Death Note Relight', year: 2007)), isFalse);
    });

    test('judul tidak berkaitan', () {
      expect(dup(_item('Breaking Bad', year: 2008)), isFalse);
    });

    test('judul satu kata tidak dicocokkan secara longgar', () {
      expect(dup(_item('Titan', year: 2013)), isFalse);
    });

    test('indeks kosong tidak mencocokkan apa pun', () {
      final empty = AnimeDedup.buildIndex(const []);
      expect(empty.isEmpty, isTrue);
      expect(AnimeDedup.matches(_item('Attack on Titan', year: 2013), empty),
          isFalse);
    });
  });

  group('AnimeDedup.withoutDuplicates', () {
    test('membuang judul yang sudah ada di AniList', () {
      final items = [
        _item('Attack on Titan', year: 2013),
        _item('Breaking Bad', year: 2008),
        _item('One Piece', year: 2023),
      ];

      final result = AnimeDedup.withoutDuplicates(items, anilist);

      expect(result.map((m) => m.title), ['Breaking Bad', 'One Piece']);
    });

    test('tanpa hasil AniList, daftar tidak berubah', () {
      final items = [_item('Attack on Titan', year: 2013)];
      expect(AnimeDedup.withoutDuplicates(items, const []), items);
    });

    test('buildIndex hanya mengindeks item AniList', () {
      final onlyTmdb = AnimeDedup.buildIndex([_item('Attack on Titan')]);
      expect(onlyTmdb.isEmpty, isTrue);
    });
  });
}
