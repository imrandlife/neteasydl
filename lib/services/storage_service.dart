import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/song.dart';

class StorageService {
  /// Request appropriate permissions on Android
  static Future<bool> requestStoragePermissions() async {
    if (!Platform.isAndroid) return true;

    try {
      // For Android 11+ (API 30+)
      if (await Permission.manageExternalStorage.isGranted) {
        return true;
      }

      final manageStatus = await Permission.manageExternalStorage.request();
      if (manageStatus.isGranted) return true;

      // For Android 10 and below
      final storageStatus = await Permission.storage.request();
      return storageStatus.isGranted;
    } catch (_) {
      return true;
    }
  }

  /// Get the base 'neteasydl' download directory in system Downloads
  static Future<Directory> getNeteasydlDir() async {
    Directory? downloadsDir;

    if (Platform.isWindows) {
      final userProfile = Platform.environment['USERPROFILE'];
      if (userProfile != null && userProfile.isNotEmpty) {
        final winDownload = Directory(p.join(userProfile, 'Downloads'));
        if (await winDownload.exists()) {
          downloadsDir = winDownload;
        }
      }
    } else if (Platform.isAndroid) {
      // Standard public Download directory on Android
      const publicDownloadPath = '/storage/emulated/0/Download';
      final dir = Directory(publicDownloadPath);
      if (await dir.exists()) {
        downloadsDir = dir;
      }
    }

    if (downloadsDir == null) {
      try {
        downloadsDir = await getDownloadsDirectory();
      } catch (_) {}
    }

    if (downloadsDir == null) {
      try {
        downloadsDir = await getApplicationDocumentsDirectory();
      } catch (_) {}
    }

    downloadsDir ??= Directory.current;

    final targetDir = Directory(p.join(downloadsDir.path, 'neteasydl'));
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    return targetDir;
  }

  /// Sanitize filename by removing invalid filesystem characters
  static String sanitizeFileName(String name) {
    // Replace invalid characters: \ / : * ? " < > | and whitespace trimming
    return name
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .trim();
  }

  /// Create and get the specific song subfolder: `songname-songid`
  static Future<Directory> getSongDir(Song song) async {
    final baseDir = await getNeteasydlDir();
    final cleanName = sanitizeFileName(song.name);
    final folderName = '$cleanName-${song.id}';
    final songDir = Directory(p.join(baseDir.path, folderName));
    if (!await songDir.exists()) {
      await songDir.create(recursive: true);
    }
    return songDir;
  }

  /// Save song name metadata in a .txt file inside the song folder
  static Future<File> writeSongInfoTxt(Directory songDir, Song song) async {
    final cleanName = sanitizeFileName(song.name);
    final file = File(p.join(songDir.path, '$cleanName.txt'));

    final content = StringBuffer()
      ..writeln('Song Title: ${song.name}')
      ..writeln('Song ID: ${song.id}')
      ..writeln('Artist: ${song.artist}')
      ..writeln('Album: ${song.album}')
      ..writeln('Duration: ${song.durationString}')
      ..writeln('Is VIP Song: ${song.isVip ? "Yes" : "No"}')
      ..writeln('Download Date: ${DateTime.now().toIso8601String()}');

    return await file.writeAsString(content.toString());
  }

  /// Get target audio file path in song directory
  static String getTargetAudioPath(Directory songDir, Song song, String targetFormat) {
    final cleanName = sanitizeFileName(song.name);
    final cleanFormat = targetFormat.toLowerCase().replaceAll('.', '');
    return p.join(songDir.path, '$cleanName.$cleanFormat');
  }

  /// Get cover image path in song directory
  static String getCoverPath(Directory songDir) {
    return p.join(songDir.path, 'cover.jpg');
  }
}
