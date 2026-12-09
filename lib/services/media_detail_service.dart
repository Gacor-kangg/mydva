import 'package:dio/dio.dart';
import '../config/api_config.dart';
import '../models/media_detail_model.dart';
import '../models/media_model.dart';
import '../utils/labels.dart';
import 'api_client.dart';
import 'api_exception.dart';
import 'translation_service.dart';

/// Detail API terpisah dari model katalog. TMDB menangani seluruh kategori
/// non-anime; AniList menangani detail dan karakter anime.
class MediaDetailService {
  final Dio _tmdb;
  final Dio _anilist;
  final Dio _kitsu;
  final TranslationService _translation;

  MediaDetailService({Dio? tmdb, Dio? anilist, Dio? kitsu, TranslationService? translation})
      : _tmdb = tmdb ?? ApiClient.create(
          baseUrl: ApiConfig.tmdbBaseUrl,
          headers: {
            'Authorization': 'Bearer ${ApiConfig.tmdbAccessToken}',
            'accept': 'application/json',
          },
          queryParameters: {'language': ApiConfig.language},
        ),
        _anilist = anilist ?? ApiClient.create(
          baseUrl: ApiConfig.anilistUrl,
          headers: {'Accept': 'application/json'},
        ),
        _kitsu = kitsu ?? ApiClient.create(
          baseUrl: ApiConfig.kitsuBaseUrl,
          headers: {'Accept': 'application/vnd.api+json'},
        ),
        _translation = translation ?? TranslationService();

  Future<MediaDetailModel> getDetail(MediaModel media) async {
    if (media.mediaType == 'Anime') {
      if (media.source == 'AniList') return _anilistDetail(media);
      // Kitsu menyediakan metadata detail, tetapi tidak memiliki endpoint
      // cast/voice actor yang setara dengan AniList.
      return _kitsuDetail(media);
    }
    return _tmdbDetail(media);
  }

  Future<MediaDetailModel> _tmdbDetail(MediaModel media) async {
    if (ApiConfig.tmdbAccessToken.isEmpty) {
      throw const ApiException('TMDB Access Token belum dikonfigurasi.');
    }
    final id = media.externalId;
    if (id == null || id.isEmpty) {
      throw const ApiException('ID TMDB untuk judul ini tidak tersedia.');
    }
    final isMovie = media.mediaType == 'Film';
    final kind = isMovie ? 'movie' : 'tv';
    try {
      final response = await Future.wait([
        _tmdb.get<dynamic>('/$kind/$id', queryParameters: {
          'append_to_response': 'credits,videos',
          'include_video_language': 'en,id,null',
        }),
      ]);
      final data = ApiClient.asJsonMap(response.first.data, source: 'TMDB');
      final credits = data['credits'] as Map<String, dynamic>? ?? {};
      final castData = credits['cast'];
      final cast = <MediaCastMember>[];
      if (castData is List) {
        for (final item in castData.take(30)) {
          if (item is! Map<String, dynamic>) continue;
          final profile = item['profile_path']?.toString();
          cast.add(MediaCastMember(
            name: item['name']?.toString() ?? 'Unknown',
            role: (item['character'] ?? item['known_for_department'] ?? '').toString(),
            imageUrl: profile == null ? null : 'https://image.tmdb.org/t/p/w185$profile',
          ));
        }
      }
      final genres = (data['genres'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map((e) => e['name'].toString()).join(', ');
      final companies = (data['production_companies'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map((e) => e['name'].toString()).join(', ');
      final networks = (data['networks'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map((e) => e['name'].toString()).join(', ');
      final dateStart = (data[isMovie ? 'release_date' : 'first_air_date'] ?? '').toString();
      final dateEnd = (data['last_air_date'] ?? '').toString();
      final info = <String, String>{
        'Type': media.mediaType,
        if (data['number_of_episodes'] != null) 'Episodes': '${data['number_of_episodes']}',
        if (data['number_of_seasons'] != null) 'Seasons': '${data['number_of_seasons']}',
        if (data['status'] != null) 'Status': Labels.airStatus(data['status'].toString()),
        if (dateStart.isNotEmpty) 'Aired': isMovie || dateEnd.isEmpty ? dateStart : '$dateStart – $dateEnd',
        if (data['runtime'] != null) 'Duration': '${data['runtime']} menit',
        if (data['episode_run_time'] is List && (data['episode_run_time'] as List).isNotEmpty)
          'Duration': '${(data['episode_run_time'] as List).first} menit per episode',
        if (genres.isNotEmpty) 'Genres': genres,
        if (companies.isNotEmpty) 'Production Companies': companies,
        if (networks.isNotEmpty) 'Networks': networks,
        if (data['original_language'] != null) 'Original Language': data['original_language'].toString().toUpperCase(),
        if (data['adult'] != null) 'Adult': data['adult'] == true ? 'Ya' : 'Tidak',
      };
      final tmdbVotes = data['vote_count'] is num
          ? (data['vote_count'] as num).toInt()
          : 0;
      final tmdbAverage = data['vote_average'];
      return MediaDetailModel(
        synopsis: data['overview']?.toString(),
        trailerKey: _pickTrailerKey(data['videos']),
        information: info,
        cast: cast,
        rating: tmdbAverage is num && tmdbVotes > 0
            ? tmdbAverage.toDouble()
            : null,
        ratingScale: 10,
        ratingSource: 'TMDB',
        voteCount: tmdbVotes,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e, source: 'TMDB');
    }
  }

  Future<MediaDetailModel> _anilistDetail(MediaModel media) async {
    final id = int.tryParse(media.externalId ?? '');
    if (id == null) throw const ApiException('ID AniList tidak valid.');
    const query = r'''query ($id: Int) { Media(id: $id, type: ANIME) {
      description(asHtml: false) format status episodes season seasonYear
      startDate { year month day } endDate { year month day }
      nextAiringEpisode { episode airingAt }
      duration source genres averageScore
      stats { scoreDistribution { score amount } }
      trailer { id site }
      studios { nodes { name } }
      tags { name rank }
      characters(sort: [ROLE, RELEVANCE], perPage: 25) {
        edges { role node { name { full } image { large } }
          voiceActors(language: JAPANESE) { name { full } image { large } }
        }
      }
    }}''';
    try {
      final response = await _anilist.post<dynamic>('', data: {
        'query': query,
        'variables': {'id': id},
      });
      final root = ApiClient.asJsonMap(response.data, source: 'AniList');
      if (root['errors'] != null) throw const ApiException('AniList gagal mengambil detail anime.');
      final data = root['data']?['Media'] as Map<String, dynamic>?;
      if (data == null) throw const ApiException('Detail anime tidak ditemukan di AniList.');
      String date(Map<String, dynamic>? d) {
        if (d == null || d['year'] == null) return '';
        return '${d['year']}-${(d['month'] ?? 1).toString().padLeft(2, '0')}-${(d['day'] ?? 1).toString().padLeft(2, '0')}';
      }
      final studios = data['studios']?['nodes'] as List? ?? [];
      final tags = data['tags'] as List? ?? [];
      final edges = data['characters']?['edges'] as List? ?? [];
      final cast = <MediaCastMember>[];
      for (final edge in edges) {
        if (edge is! Map<String, dynamic>) continue;
        final character = edge['node'] as Map<String, dynamic>? ?? {};
        final actors = edge['voiceActors'] as List? ?? [];
        final actor = actors.isNotEmpty && actors.first is Map<String, dynamic>
            ? actors.first as Map<String, dynamic> : null;
        cast.add(MediaCastMember(
          name: character['name']?['full']?.toString() ?? 'Unknown',
          role: edge['role']?.toString() ?? 'Character',
          imageUrl: character['image']?['large']?.toString(),
          secondaryName: actor?['name']?['full']?.toString(),
          secondaryRole: actor == null ? null : 'Japanese Voice Actor',
          secondaryImageUrl: actor?['image']?['large']?.toString(),
        ));
      }
      final airing = data['nextAiringEpisode'] as Map<String, dynamic>?;
      final info = <String, String>{
        if (data['format'] != null) 'Type': data['format'].toString(),
        if (data['episodes'] != null) 'Episodes': data['episodes'].toString(),
        if (data['status'] != null) 'Status': Labels.airStatus(data['status'].toString()),
        if (date(data['startDate']) .isNotEmpty) 'Aired': '${date(data['startDate'])} – ${date(data['endDate']).isEmpty ? '?' : date(data['endDate'])}',
        if (data['season'] != null) 'Premiered': '${data['season']} ${data['seasonYear'] ?? ''}'.trim(),
        if (airing != null) 'Next Episode': 'Episode ${airing['episode']}',
        if (data['duration'] != null) 'Duration': '${data['duration']} menit per episode',
        if (data['source'] != null) 'Source': data['source'].toString().replaceAll('_', ' '),
        if (data['genres'] is List && (data['genres'] as List).isNotEmpty) 'Genres': (data['genres'] as List).join(', '),
        if (tags.isNotEmpty) 'Themes': tags.whereType<Map<String, dynamic>>().where((t) => (t['rank'] as num? ?? 0) >= 50).map((t) => t['name'].toString()).join(', '),
        if (studios.isNotEmpty) 'Studios': studios.whereType<Map<String, dynamic>>().map((s) => s['name'].toString()).join(', '),
      };
      final originalSynopsis = data['description']?.toString();
      final synopsis = await _translateSynopsis(originalSynopsis);
      String? trailerKey;
      final trailer = data['trailer'];
      if (trailer is Map && trailer['site'] == 'youtube') {
        trailerKey = trailer['id']?.toString();
      }
      final aniScore = data['averageScore'];
      return MediaDetailModel(
        synopsis: synopsis,
        trailerKey: trailerKey,
        information: info,
        cast: cast,
        rating: aniScore is num ? aniScore.toDouble() : null,
        ratingScale: 100,
        ratingSource: 'AniList',
        voteCount: MediaModel.parseAniListVoteCount(data['stats']),
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e, source: 'AniList');
    }
  }

  Future<MediaDetailModel> _kitsuDetail(MediaModel media) async {
    final id = media.externalId;
    if (id == null || id.isEmpty) throw const ApiException('ID Kitsu tidak tersedia.');
    try {
      final response = await _kitsu.get<dynamic>('/anime/$id');
      final root = ApiClient.asJsonMap(response.data, source: 'Kitsu');
      final a = root['data']?['attributes'] as Map<String, dynamic>? ?? {};
      final info = <String, String>{
        if (a['showType'] != null) 'Type': a['showType'].toString(),
        if (a['episodeCount'] != null) 'Episodes': a['episodeCount'].toString(),
        if (a['status'] != null) 'Status': Labels.airStatus(a['status'].toString()),
        if (a['startDate'] != null) 'Aired': '${a['startDate']} – ${a['endDate'] ?? '?'}',
        if (a['episodeLength'] != null) 'Duration': '${a['episodeLength']} menit per episode',
        if (a['ageRating'] != null) 'Rating': '${a['ageRating']} ${a['ageRatingGuide'] ?? ''}'.trim(),
      };
      final originalSynopsis = a['synopsis']?.toString();
      final synopsis = await _translateSynopsis(originalSynopsis);
      final yt = a['youtubeVideoId']?.toString();
      final kitsuRaw = a['averageRating'];
      final kitsuScore =
          kitsuRaw is num ? kitsuRaw.toDouble() : double.tryParse('$kitsuRaw');
      return MediaDetailModel(
        synopsis: synopsis,
        trailerKey: (yt != null && yt.isNotEmpty) ? yt : null,
        information: info,
        rating: kitsuScore,
        ratingScale: 100,
        ratingSource: 'Kitsu',
        voteCount: MediaModel.parseKitsuVoteCount(a['ratingFrequencies']),
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e, source: 'Kitsu');
    }
  }

  /// Terjemahkan sinopsis anime ke Bahasa Indonesia.
  /// Jika penerjemahan gagal, pertahankan teks asli agar sinopsis tetap tampil.
  Future<String?> _translateSynopsis(String? synopsis) async {
    final original = synopsis?.trim();
    if (original == null || original.isEmpty) return synopsis;

    try {
      return await _translation.toIndonesian(original);
    } catch (_) {
      return original;
    }
  }

  /// Memilih video YouTube terbaik: Trailer resmi, Trailer, lalu Teaser.
  String? _pickTrailerKey(dynamic videos) {
    final results = videos is Map ? videos['results'] : null;
    if (results is! List) return null;

    final youtube = results
        .whereType<Map<String, dynamic>>()
        .where((v) =>
            v['site'] == 'YouTube' && (v['key'] ?? '').toString().isNotEmpty)
        .toList();

    Map<String, dynamic>? pick(bool Function(Map<String, dynamic>) test) {
      for (final v in youtube) {
        if (test(v)) return v;
      }
      return null;
    }

    final best = pick((v) => v['type'] == 'Trailer' && v['official'] == true) ??
        pick((v) => v['type'] == 'Trailer') ??
        pick((v) => v['type'] == 'Teaser');
    return best?['key']?.toString();
  }

  void dispose() {
    _tmdb.close();
    _anilist.close();
    _kitsu.close();
    _translation.dispose();
  }
}