class NeteasePlaylist {
  final int id;
  final String name;
  final String coverImgUrl;
  final int trackCount;
  final int playCount;
  final String creatorNickname;
  final bool isFavorite;

  NeteasePlaylist({
    required this.id,
    required this.name,
    required this.coverImgUrl,
    required this.trackCount,
    required this.playCount,
    required this.creatorNickname,
    this.isFavorite = false,
  });

  static String ensureHttps(String url) {
    if (url.startsWith('http://')) {
      return url.replaceFirst('http://', 'https://');
    }
    return url;
  }

  factory NeteasePlaylist.fromJson(Map<String, dynamic> json, {bool isFavorite = false}) {
    final creator = json['creator'] as Map<String, dynamic>? ?? {};
    final name = json['name']?.toString() ?? 'Untitled Playlist';
    var rawCover = json['coverImgUrl']?.toString() ??
        json['coverImg']?.toString() ??
        json['picUrl']?.toString() ??
        '';

    return NeteasePlaylist(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      name: name,
      coverImgUrl: ensureHttps(rawCover),
      trackCount: json['trackCount'] as int? ?? 0,
      playCount: json['playCount'] as int? ?? 0,
      creatorNickname: creator['nickname']?.toString() ?? '',
      isFavorite: isFavorite || name.contains('我喜欢的音乐'),
    );
  }
}
