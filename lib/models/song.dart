class Song {
  final int id;
  final String name;
  final String artist;
  final String album;
  final String picUrl;
  final int durationMs;
  final int fee; // 0: free, 1: VIP, 4: paid album, 8: free low quality

  Song({
    required this.id,
    required this.name,
    required this.artist,
    required this.album,
    required this.picUrl,
    required this.durationMs,
    required this.fee,
  });

  bool get isVip => fee == 1 || fee == 4;

  String get durationString {
    final totalSeconds = (durationMs / 1000).round();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  static String ensureHttps(String url) {
    if (url.startsWith('http://')) {
      return url.replaceFirst('http://', 'https://');
    }
    return url;
  }

  static bool _isPlaceholderPic(String url) {
    if (url.isEmpty) return true;
    // Known Netease default silhouette placeholder avatar
    if (url.contains('5639395138885805') || url.contains('default_avatar')) {
      return true;
    }
    return false;
  }

  factory Song.fromSearchJson(Map<String, dynamic> json) {
    // Artists can be in 'ar' or 'artists'
    final artistsList = json['ar'] as List? ?? json['artists'] as List? ?? [];
    final artistNames = artistsList
        .map((a) => a['name']?.toString() ?? '')
        .where((n) => n.isNotEmpty)
        .join(', ');

    // Album can be in 'al' (cloudsearch) or 'album' (search)
    final albumObj = json['al'] as Map<String, dynamic>? ??
        json['album'] as Map<String, dynamic>? ??
        {};

    var picUrl = albumObj['picUrl']?.toString() ?? '';
    if (_isPlaceholderPic(picUrl)) {
      picUrl = '';
    } else {
      picUrl = ensureHttps(picUrl);
    }

    return Song(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      name: json['name']?.toString() ?? 'Unknown Song',
      artist: artistNames.isEmpty ? 'Unknown Artist' : artistNames,
      album: albumObj['name']?.toString() ?? '',
      picUrl: picUrl,
      durationMs: json['dt'] is int
          ? json['dt']
          : (json['duration'] is int
              ? json['duration']
              : int.tryParse((json['dt'] ?? json['duration'] ?? '0').toString()) ?? 0),
      fee: json['fee'] is int
          ? json['fee']
          : int.tryParse(json['fee']?.toString() ?? '0') ?? 0,
    );
  }

  factory Song.fromDetailJson(Map<String, dynamic> json) {
    final arList = json['ar'] as List? ?? json['artists'] as List? ?? [];
    final artistNames = arList
        .map((a) => a['name']?.toString() ?? '')
        .where((n) => n.isNotEmpty)
        .join(', ');

    final alObj = json['al'] as Map<String, dynamic>? ??
        json['album'] as Map<String, dynamic>? ??
        {};

    var picUrl = alObj['picUrl']?.toString() ?? alObj['blurPicUrl']?.toString() ?? '';
    if (_isPlaceholderPic(picUrl)) {
      picUrl = '';
    } else {
      picUrl = ensureHttps(picUrl);
    }

    return Song(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      name: json['name']?.toString() ?? 'Unknown Song',
      artist: artistNames.isEmpty ? 'Unknown Artist' : artistNames,
      album: alObj['name']?.toString() ?? '',
      picUrl: picUrl,
      durationMs: json['dt'] is int
          ? json['dt']
          : (json['duration'] is int
              ? json['duration']
              : int.tryParse((json['dt'] ?? json['duration'] ?? '0').toString()) ?? 0),
      fee: json['fee'] is int
          ? json['fee']
          : int.tryParse(json['fee']?.toString() ?? '0') ?? 0,
    );
  }

  Song copyWith({
    int? id,
    String? name,
    String? artist,
    String? album,
    String? picUrl,
    int? durationMs,
    int? fee,
  }) {
    return Song(
      id: id ?? this.id,
      name: name ?? this.name,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      picUrl: picUrl ?? this.picUrl,
      durationMs: durationMs ?? this.durationMs,
      fee: fee ?? this.fee,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'artist': artist,
        'album': album,
        'picUrl': picUrl,
        'durationMs': durationMs,
        'fee': fee,
      };

  factory Song.fromJson(Map<String, dynamic> json) => Song(
        id: json['id'] as int? ?? 0,
        name: json['name'] as String? ?? '',
        artist: json['artist'] as String? ?? '',
        album: json['album'] as String? ?? '',
        picUrl: json['picUrl'] as String? ?? '',
        durationMs: json['durationMs'] as int? ?? 0,
        fee: json['fee'] as int? ?? 0,
      );
}
