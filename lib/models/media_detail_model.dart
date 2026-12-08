class MediaDetailModel {
  final String? synopsis;
  final String? trailerKey; 
  final Map<String, String> information;
  final List<MediaCastMember> cast;

  /// Rating dan jumlah vote dari detail API (selalu terisi walau halaman dibuka
  /// dari My List yang hanya menyimpan metadata dasar).
  final double? rating;
  final int? ratingScale;
  final String? ratingSource;
  final int? voteCount;

  const MediaDetailModel({
    this.synopsis,
    this.trailerKey,
    this.information = const {},
    this.cast = const [],
    this.rating,
    this.ratingScale,
    this.ratingSource,
    this.voteCount,
  });
}

class MediaCastMember {
  final String name;
  final String role;
  final String? imageUrl;
  final String? secondaryName;
  final String? secondaryRole;
  final String? secondaryImageUrl;

  const MediaCastMember({
    required this.name,
    required this.role,
    this.imageUrl,
    this.secondaryName,
    this.secondaryRole,
    this.secondaryImageUrl,
  });
}