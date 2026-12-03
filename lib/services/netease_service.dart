import 'dart:convert';
import 'package:dio/dio.dart';
import '../models/playlist.dart';
import '../models/song.dart';
import '../models/user_profile.dart';
import 'netease_crypto.dart';

class AudioUrlResult {
  final String url;
  final String format; // 'mp3', 'flac', etc.
  final int bitrate;
  final bool isOuterFallback;

  AudioUrlResult({
    required this.url,
    required this.format,
    required this.bitrate,
    this.isOuterFallback = false,
  });
}

class NeteaseService {
  final Dio _dio;

  NeteaseService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 15),
                headers: {
                  'User-Agent':
                      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
                  'Referer': 'https://music.163.com/',
                  'Cookie': 'os=pc; appver=2.9.7;',
                },
              ),
            );

  /// Clean cookie string: strips server response directives (Path, Domain, Expires, etc.)
  /// and formats into clean client HTTP Cookie header string.
  static String cleanCookies(String rawCookies) {
    if (rawCookies.isEmpty) return '';
    final ignored = {
      'path',
      'domain',
      'expires',
      'max-age',
      'samesite',
      'httponly',
      'secure',
    };

    final Map<String, String> map = {};
    final regExp = RegExp(r'([a-zA-Z0-9_\-\.]+)=([^;,\r\n]+)');
    for (final match in regExp.allMatches(rawCookies)) {
      final key = match.group(1)!.trim();
      final value = match.group(2)!.trim();
      if (!ignored.contains(key.toLowerCase())) {
        map[key] = value;
      }
    }

    map.putIfAbsent('os', () => 'pc');
    map.putIfAbsent('appver', () => '2.9.7');

    return map.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }

  /// Search music by keyword using CloudSearch (returns rich song and album info with real covers)
  Future<List<Song>> search(String keyword, {int limit = 30, int offset = 0}) async {
    try {
      // 1. Try modern cloudsearch API
      final response = await _dio.post(
        'https://music.163.com/api/cloudsearch/pc',
        data: 's=${Uri.encodeQueryComponent(keyword)}&type=1&offset=$offset&limit=$limit',
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );

      final dynamic data = response.data is String
          ? jsonDecode(response.data as String)
          : response.data;

      final songsJson = data?['result']?['songs'] as List? ?? [];
      if (songsJson.isNotEmpty) {
        return songsJson
            .map((item) => Song.fromSearchJson(Map<String, dynamic>.from(item as Map)))
            .toList();
      }

      // 2. Fallback to web search
      final fallbackRes = await _dio.post(
        'https://music.163.com/api/search/get/web',
        data: 's=${Uri.encodeQueryComponent(keyword)}&type=1&offset=$offset&limit=$limit',
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );

      final dynamic fallbackData = fallbackRes.data is String
          ? jsonDecode(fallbackRes.data as String)
          : fallbackRes.data;

      final fbSongs = fallbackData?['result']?['songs'] as List? ?? [];
      return fbSongs
          .map((item) => Song.fromSearchJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    } catch (e) {
      throw Exception('Search failed: $e');
    }
  }

  /// Get details for a song by song ID (including full resolution album art)
  Future<Song?> getSongDetail(int songId) async {
    try {
      final response = await _dio.get(
        'https://music.163.com/api/song/detail?ids=[$songId]',
      );

      final dynamic data = response.data is String
          ? jsonDecode(response.data as String)
          : response.data;

      final songs = data?['songs'] as List? ?? [];
      if (songs.isNotEmpty) {
        return Song.fromDetailJson(Map<String, dynamic>.from(songs.first as Map));
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get song detail: $e');
    }
  }

  /// Get the standard outer player download URL
  String getOuterPlayerUrl(int songId) {
    return 'https://music.163.com/song/media/outer/url?id=$songId.mp3';
  }

  /// Resolve direct audio URL
  Future<AudioUrlResult> resolveAudioUrl(
    Song song, {
    String? cookies,
    String level = 'lossless',
  }) async {
    final clean = (cookies != null && cookies.isNotEmpty) ? cleanCookies(cookies) : null;
    final effectiveCookie = clean ??
        'os=pc; appver=2.9.7; osver=Microsoft-Windows-10-Professional-build-19045-64bit;';

    // 1. Try modern EAPI player URL v1 (supports full high quality audio streams & VIP tokens)
    final candidateLevels = {level, 'exhigh', 'standard'}.toList();
    for (final candidateLevel in candidateLevels) {
      try {
        final payload = {
          'ids': '[${song.id}]',
          'level': candidateLevel, // 'lossless', 'exhigh', 'standard'
          'encodeType': 'flac',
        };
        final encrypted = NeteaseCrypto.eapi('/api/song/enhance/player/url/v1', payload);

        final res = await _dio.post(
          'https://interface.music.163.com/eapi/song/enhance/player/url/v1',
          data: 'params=${encrypted['params']}',
          options: Options(
            contentType: Headers.formUrlEncodedContentType,
            headers: {
              'Cookie': effectiveCookie,
            },
          ),
        );

        final dynamic data = res.data is String ? jsonDecode(res.data as String) : res.data;
        final list = data?['data'] as List? ?? [];
        if (list.isNotEmpty) {
          final item = list.first as Map<String, dynamic>;
          final url = item['url']?.toString();
          final isTrial = item['freeTrialInfo'] != null ||
              (item['freeTimeTrialPrivilege'] != null &&
                  (item['freeTimeTrialPrivilege']['remainTime'] as int? ?? 0) > 0);
          final is404 = url == null ||
              url.isEmpty ||
              url.contains('404') ||
              (item['code'] as int? ?? 200) == 404;

          if (!is404) {
            // For VIP tracks, never accept a 30s trial snippet
            if (!song.isVip || !isTrial) {
              final type = (item['type']?.toString().toLowerCase()) ?? 'mp3';
              final br = item['br'] as int? ?? 320000;
              return AudioUrlResult(
                url: url,
                format: type.isEmpty ? 'mp3' : type,
                bitrate: br,
                isOuterFallback: false,
              );
            }
          }
        }
      } catch (_) {}
    }

    // 2. Try the public enhance player url endpoint (only accept if not a 30s trial for VIP)
    try {
      final enhHeaders = <String, dynamic>{};
      if (clean != null) {
        enhHeaders['Cookie'] = clean;
      }

      final enhanceRes = await _dio.get(
        'https://music.163.com/api/song/enhance/player/url?id=${song.id}&ids=[${song.id}]&br=320000',
        options: Options(headers: enhHeaders),
      );
      final dynamic enhData = enhanceRes.data is String
          ? jsonDecode(enhanceRes.data as String)
          : enhanceRes.data;
      final dataList = enhData?['data'] as List? ?? [];
      if (dataList.isNotEmpty) {
        final item = dataList.first as Map<String, dynamic>;
        final url = item['url']?.toString();
        final isTrial = item['freeTrialInfo'] != null ||
            (item['freeTimeTrialPrivilege'] != null &&
                (item['freeTimeTrialPrivilege']['remainTime'] as int? ?? 0) > 0);
        final is404 = url == null || url.isEmpty || url.contains('404');

        if (!is404) {
          if (!song.isVip || !isTrial) {
            final type = (item['type']?.toString().toLowerCase()) ?? 'mp3';
            final br = item['br'] as int? ?? 128000;
            return AudioUrlResult(
              url: url,
              format: type.isEmpty ? 'mp3' : type,
              bitrate: br,
              isOuterFallback: false,
            );
          }
        }
      }
    } catch (_) {}

    // 3. Try Outer Player URL redirect with full redirect resolution (for non-VIP songs)
    if (!song.isVip) {
      final outerUrl = getOuterPlayerUrl(song.id);
      try {
        final res = await _dio.get(
          outerUrl,
          options: Options(
            followRedirects: true,
            maxRedirects: 5,
            validateStatus: (status) => (status ?? 0) < 400,
          ),
        );

        final finalUrl = res.realUri.toString();
        if (!finalUrl.contains('music.163.com/404')) {
          return AudioUrlResult(
            url: finalUrl,
            format: 'mp3',
            bitrate: 128000,
            isOuterFallback: true,
          );
        }
      } catch (_) {}
    }

    // 4. If this is a VIP song or 404 was returned, throw clear error
    if (song.isVip) {
      throw Exception(
        'VIP Song: Please make sure you are logged in with an active VIP account to play or download this song.',
      );
    }

    // Default outer fallback
    return AudioUrlResult(
      url: getOuterPlayerUrl(song.id),
      format: 'mp3',
      bitrate: 128000,
      isOuterFallback: true,
    );
  }

  /// Parse text shared from Netease Cloud Music app (e.g. from Android share sheet)
  Future<Song?> parseSharedText(String text) async {
    final regExp = RegExp(
      r'https?:\/\/(?:163cn\.tv\/[a-zA-Z0-9]+|(?:y\.)?music\.163\.com[^\s]+)',
    );
    final match = regExp.firstMatch(text);
    if (match == null) return null;

    final rawUrl = match.group(0)!;
    int? songId;

    if (rawUrl.contains('163cn.tv')) {
      try {
        final redirectClient = Dio(BaseOptions(
          followRedirects: false,
          validateStatus: (status) => (status ?? 0) < 400,
          headers: {
            'User-Agent':
                'Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 CloudMusic/8.8.88',
          },
        ));
        final res = await redirectClient.get(rawUrl);
        final location = res.headers['location']?.first;
        if (location != null) {
          final uri = Uri.parse(location);
          final idParam = uri.queryParameters['id'];
          if (idParam != null) {
            songId = int.tryParse(idParam);
          }
        }
      } catch (_) {}
    } else {
      final uri = Uri.parse(rawUrl);
      final idParam = uri.queryParameters['id'];
      if (idParam != null) {
        songId = int.tryParse(idParam);
      } else {
        final songMatch = RegExp(r'song\/(\d+)').firstMatch(rawUrl);
        if (songMatch != null) {
          songId = int.tryParse(songMatch.group(1)!);
        }
      }
    }

    if (songId != null) {
      return await getSongDetail(songId);
    }
    return null;
  }

  // --- Playlists & User Library ---

  /// Fetch user playlists (including "我喜欢的音乐" Favorite Songs)
  Future<List<NeteasePlaylist>> getUserPlaylists(int userId, String cookies) async {
    final clean = cleanCookies(cookies);
    try {
      final res = await _dio.get(
        'https://music.163.com/api/user/playlist?uid=$userId&limit=60&offset=0',
        options: Options(
          headers: {
            'Cookie': clean,
          },
        ),
      );

      final dynamic data = res.data is String ? jsonDecode(res.data as String) : res.data;
      final playlists = data?['playlist'] as List? ?? [];

      return playlists.asMap().entries.map((entry) {
        final index = entry.key;
        final item = Map<String, dynamic>.from(entry.value as Map);
        // The first playlist returned is always the user's "我喜欢的音乐" (Favorite Songs)
        return NeteasePlaylist.fromJson(item, isFavorite: index == 0);
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch user playlists: $e');
    }
  }

  /// Fetch songs in a specific playlist (fetching ALL songs via trackIds and song detail)
  Future<List<Song>> getPlaylistTracks(int playlistId, {String? cookies}) async {
    final clean = (cookies != null && cookies.isNotEmpty) ? cleanCookies(cookies) : null;
    final headers = <String, dynamic>{};
    if (clean != null) {
      headers['Cookie'] = clean;
    }

    try {
      final res = await _dio.get(
        'https://music.163.com/api/v6/playlist/detail?id=$playlistId',
        options: Options(headers: headers),
      );

      final dynamic data = res.data is String ? jsonDecode(res.data as String) : res.data;
      final playlist = data?['playlist'] as Map<String, dynamic>? ?? {};
      final trackIds = (playlist['trackIds'] as List? ?? [])
          .map((t) => (t as Map)['id'])
          .whereType<int>()
          .toList();

      // If trackIds is present, fetch full song details in batches of 400
      if (trackIds.isNotEmpty) {
        final List<Song> allSongs = [];
        const chunkSize = 400;
        for (var i = 0; i < trackIds.length; i += chunkSize) {
          final chunk = trackIds.sublist(
            i,
            (i + chunkSize > trackIds.length) ? trackIds.length : i + chunkSize,
          );
          final cParam = chunk.map((id) => '{"id":$id}').join(',');
          final songsRes = await _dio.post(
            'https://music.163.com/api/v3/song/detail',
            data: 'c=[$cParam]',
            options: Options(
              contentType: Headers.formUrlEncodedContentType,
              headers: headers,
            ),
          );
          final dynamic songsData =
              songsRes.data is String ? jsonDecode(songsRes.data as String) : songsRes.data;
          final songsList = songsData?['songs'] as List? ?? [];
          allSongs.addAll(
            songsList.map((item) => Song.fromDetailJson(Map<String, dynamic>.from(item as Map))),
          );
        }
        return allSongs;
      }

      // Fallback to tracks array if trackIds was empty
      final tracks = playlist['tracks'] as List? ?? [];
      return tracks
          .map((item) => Song.fromDetailJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    } catch (e) {
      // Fallback legacy endpoint
      try {
        final fbRes = await _dio.get(
          'https://music.163.com/api/playlist/detail?id=$playlistId',
          options: Options(headers: headers),
        );
        final dynamic fbData = fbRes.data is String ? jsonDecode(fbRes.data as String) : fbRes.data;
        final fbPlaylist = fbData?['result'] ?? fbData?['playlist'];
        final fbTracks = fbPlaylist?['tracks'] as List? ?? [];
        return fbTracks
            .map((item) => Song.fromDetailJson(Map<String, dynamic>.from(item as Map)))
            .toList();
      } catch (e2) {
        throw Exception('Failed to fetch playlist tracks: $e2');
      }
    }
  }

  // --- QR Code Authentication ---

  /// Request a new QR code unikey
  Future<String> getQrKey() async {
    final res = await _dio.post(
      'https://music.163.com/api/login/qrcode/unikey',
      data: 'type=1',
      options: Options(contentType: Headers.formUrlEncodedContentType),
    );
    final dynamic data = res.data is String ? jsonDecode(res.data as String) : res.data;
    final unikey = data?['unikey']?.toString();
    if (unikey == null || unikey.isEmpty) {
      throw Exception('Failed to generate QR unikey');
    }
    return unikey;
  }

  /// Generate the URL for QR code rendering
  String getQrUrl(String unikey) {
    return 'https://music.163.com/login?codekey=$unikey';
  }

  /// Check QR scan status
  Future<Map<String, dynamic>> checkQrStatus(String unikey) async {
    final res = await _dio.post(
      'https://music.163.com/api/login/qrcode/client/login',
      data: 'key=$unikey&type=1',
      options: Options(contentType: Headers.formUrlEncodedContentType),
    );

    final dynamic data = res.data is String ? jsonDecode(res.data as String) : res.data;
    final code = data?['code'] as int? ?? 0;
    final message = data?['message']?.toString() ?? '';
    final cookie = data?['cookie']?.toString();
    final cookiesHeader = res.headers['set-cookie']?.join('; ') ?? '';

    final rawCookie = (cookie != null && cookie.isNotEmpty) ? cookie : cookiesHeader;
    final cleaned = cleanCookies(rawCookie);

    return {
      'code': code,
      'message': message,
      'cookie': cleaned,
    };
  }

  /// Get current user profile and VIP info from cookie
  Future<UserProfile?> getUserProfile(String cookies) async {
    final clean = cleanCookies(cookies);
    try {
      final res = await _dio.get(
        'https://music.163.com/api/w/nuser/account/get',
        options: Options(
          headers: {
            'Cookie': clean,
          },
        ),
      );

      final dynamic data = res.data is String ? jsonDecode(res.data as String) : res.data;
      if (data != null && (data['code'] == 200 || data['profile'] != null)) {
        var profile = UserProfile.fromJson(Map<String, dynamic>.from(data as Map))
            .copyWith(cookies: clean);

        // If not detected as VIP by account/get, check the dedicated VIP membership client endpoint
        if (!profile.isVip) {
          try {
            final vipRes = await _dio.get(
              'https://music.163.com/api/music-vip-membership/client/vip/info',
              options: Options(
                headers: {
                  'Cookie': clean,
                },
              ),
            );
            final dynamic vipData =
                vipRes.data is String ? jsonDecode(vipRes.data as String) : vipRes.data;
            final vInfo = vipData?['data'];
            if (vInfo != null) {
              final userVipState = vInfo['userVipState'] as int? ?? 0;
              final vipCode = vInfo['vipCode'] as int? ?? 0;
              final redVipAnnual = vInfo['redVipAnnualCount'] as int? ?? 0;
              final associator = vInfo['associator'] as Map<String, dynamic>?;
              final hasAssociator = associator != null &&
                  (associator['rights'] == true || (associator['vipCode'] as int? ?? 0) > 0);

              if (userVipState > 0 || vipCode > 0 || redVipAnnual > 0 || hasAssociator) {
                profile = profile.copyWith(isVip: true, vipType: vipCode > 0 ? vipCode : 11);
              }
            }
          } catch (_) {}
        }

        return profile;
      }
    } catch (_) {}
    return null;
  }
}
