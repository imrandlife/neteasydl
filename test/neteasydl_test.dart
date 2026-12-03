import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:neteasydl/models/playlist.dart';
import 'package:neteasydl/models/song.dart';
import 'package:neteasydl/models/download_task.dart';
import 'package:neteasydl/models/user_profile.dart';
import 'package:neteasydl/services/netease_crypto.dart';
import 'package:neteasydl/services/netease_service.dart';
import 'package:neteasydl/services/storage_service.dart';

void main() {
  group('Song Model Tests', () {
    test('Parse song from search JSON correctly', () {
      final json = {
        'id': 186016,
        'name': '晴天',
        'artists': [
          {'id': 6452, 'name': '周杰伦'}
        ],
        'album': {
          'id': 18896,
          'name': '叶惠美',
          'picUrl': 'https://p1.music.126.net/test.jpg'
        },
        'duration': 269000,
        'fee': 1,
      };

      final song = Song.fromSearchJson(json);
      expect(song.id, equals(186016));
      expect(song.name, equals('晴天'));
      expect(song.artist, equals('周杰伦'));
      expect(song.album, equals('叶惠美'));
      expect(song.picUrl, equals('https://p1.music.126.net/test.jpg'));
      expect(song.durationString, equals('04:29'));
      expect(song.isVip, isTrue);
    });

    test('Filter out placeholder silhouette avatar URL', () {
      final json = {
        'id': 12345,
        'name': 'Test',
        'ar': [
          {'name': 'Singer'}
        ],
        'al': {
          'name': 'Album',
          'picUrl': 'https://p4.music.126.net/6y-UleORITEDbvrOLV0Q8A==/5639395138885805.jpg'
        },
        'dt': 180000,
      };

      final song = Song.fromSearchJson(json);
      // Silhouette placeholder should be discarded
      expect(song.picUrl, isEmpty);
    });

    test('Ensure HTTPS upgrades http URLs for covers and albums', () {
      final json = {
        'id': 12345,
        'name': 'Test',
        'ar': [
          {'name': 'Singer'}
        ],
        'al': {
          'name': 'Album',
          'picUrl': 'http://p1.music.126.net/xyz/123.jpg',
        },
        'dt': 180000,
      };

      final song = Song.fromSearchJson(json);
      expect(song.picUrl, equals('https://p1.music.126.net/xyz/123.jpg'));
    });

    test('Parse free song from detail JSON', () {
      final json = {
        'id': 99999,
        'name': 'Free Track',
        'ar': [
          {'id': 1, 'name': 'Artist A'},
          {'id': 2, 'name': 'Artist B'}
        ],
        'al': {
          'id': 10,
          'name': 'Album Free',
          'picUrl': 'http://example.com/cover.jpg'
        },
        'dt': 180000,
        'fee': 0,
      };

      final song = Song.fromDetailJson(json);
      expect(song.id, equals(99999));
      expect(song.artist, equals('Artist A, Artist B'));
      expect(song.durationString, equals('03:00'));
      expect(song.isVip, isFalse);
      expect(song.picUrl, equals('https://example.com/cover.jpg'));
    });
  });

  group('User Profile & VIP Model Tests', () {
    test('Parse UserProfile with traditional vipType in account', () {
      final json = {
        'account': {'id': 12345, 'vipType': 11},
        'profile': {'nickname': 'TestUser', 'avatarUrl': 'http://avatar.jpg'},
      };

      final profile = UserProfile.fromJson(json);
      expect(profile.userId, equals(12345));
      expect(profile.nickname, equals('TestUser'));
      expect(profile.isVip, isTrue);
      expect(profile.avatarUrl, equals('https://avatar.jpg'));
    });

    test('Parse UserProfile with modern Black Vinyl VIP in vipRights', () {
      final json = {
        'account': {'id': 54321, 'vipType': 0},
        'profile': {
          'nickname': 'VipUser',
          'vipType': 0,
          'vipRights': {
            'associator': {'rights': true, 'vipCode': 100},
            'redVipAnnualCount': 1,
          },
        },
      };

      final profile = UserProfile.fromJson(json);
      expect(profile.userId, equals(54321));
      expect(profile.isVip, isTrue);
    });

    test('Parse NeteasePlaylist and detect favorite songs playlist with HTTPS cover', () {
      final json = {
        'id': 88888,
        'name': '我喜欢的音乐',
        'coverImgUrl': 'http://p1.music.126.net/cover.jpg',
        'trackCount': 42,
        'playCount': 100,
        'creator': {'nickname': 'Me'},
      };

      final playlist = NeteasePlaylist.fromJson(json);
      expect(playlist.id, equals(88888));
      expect(playlist.name, equals('我喜欢的音乐'));
      expect(playlist.isFavorite, isTrue);
      expect(playlist.trackCount, equals(42));
      expect(playlist.coverImgUrl, equals('https://p1.music.126.net/cover.jpg'));
    });
  });

  group('Cookie Cleaning Tests', () {
    test('cleanCookies strips Set-Cookie response directives', () {
      const raw =
          'MUSIC_U=abcdef123456; Max-Age=1296000; Expires=Sat, 21 Nov 2026 14:02:11 GMT; Path=/; Domain=.music.163.com; __csrf=xyz987; SameSite=None; Secure';
      final cleaned = NeteaseService.cleanCookies(raw);
      expect(cleaned.contains('MUSIC_U=abcdef123456'), isTrue);
      expect(cleaned.contains('__csrf=xyz987'), isTrue);
      expect(cleaned.contains('Expires'), isFalse);
      expect(cleaned.contains('Path=/'), isFalse);
      expect(cleaned.contains('Domain='), isFalse);
      expect(cleaned.contains('os=pc'), isTrue);
      expect(cleaned.contains('appver=2.9.7'), isTrue);
    });
  });

  group('StorageService Path & Sanitization Tests', () {
    test('Sanitize file and folder names properly', () {
      const dirtyName = 'Song / Title : "With" * Special ? <Chars> |';
      final clean = StorageService.sanitizeFileName(dirtyName);
      expect(clean.contains('/'), isFalse);
      expect(clean.contains('\\'), isFalse);
      expect(clean.contains(':'), isFalse);
      expect(clean.contains('*'), isFalse);
      expect(clean.contains('?'), isFalse);
      expect(clean.contains('"'), isFalse);
      expect(clean.contains('<'), isFalse);
      expect(clean.contains('>'), isFalse);
      expect(clean.contains('|'), isFalse);
    });

    test('Generate correct target audio filename based on target format', () {
      final song = Song(
        id: 123456,
        name: 'My Best Song',
        artist: 'Artist',
        album: 'Album',
        picUrl: '',
        durationMs: 120000,
        fee: 0,
      );

      final dummyDir = Directory('C:\\test\\dir');
      final wavPath = StorageService.getTargetAudioPath(dummyDir, song, 'wav');
      final mp3Path = StorageService.getTargetAudioPath(dummyDir, song, 'MP3');

      expect(wavPath.endsWith('My Best Song.wav'), isTrue);
      expect(mp3Path.endsWith('My Best Song.mp3'), isTrue);
    });
  });

  group('Netease Crypto Tests', () {
    test('Weapi produces params and encSecKey', () {
      final payload = {
        'ids': '[186016]',
        'level': 'standard',
      };
      final result = NeteaseCrypto.weapi(payload);
      expect(result.containsKey('params'), isTrue);
      expect(result.containsKey('encSecKey'), isTrue);
      expect(result['params']!.isNotEmpty, isTrue);
      expect(result['encSecKey']!.length, equals(256));
    });

    test('Eapi produces valid uppercase hex encrypted params', () {
      final payload = {
        'ids': '[186016]',
        'level': 'lossless',
        'encodeType': 'flac',
      };
      final result = NeteaseCrypto.eapi('/api/song/enhance/player/url/v1', payload);
      expect(result.containsKey('params'), isTrue);
      expect(result['params']!.isNotEmpty, isTrue);
      expect(RegExp(r'^[0-9A-F]+$').hasMatch(result['params']!), isTrue);
    });
  });

  group('DownloadTask State Tests', () {
    test('Task initializes with pending state and 0 progress', () {
      final song = Song(
        id: 1,
        name: 'Test',
        artist: 'A',
        album: 'B',
        picUrl: '',
        durationMs: 60000,
        fee: 0,
      );

      final task = DownloadTask(
        taskId: 't-1',
        song: song,
        targetFormat: 'wav',
        downloadCover: true,
        downloadInfoTxt: true,
      );

      expect(task.status, equals(TaskStatus.pending));
      expect(task.progress, equals(0.0));
      expect(task.targetFormat, equals('wav'));
    });
  });
}
