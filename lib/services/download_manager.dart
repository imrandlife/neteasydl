import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../models/download_task.dart';
import '../models/song.dart';
import 'audio_converter_service.dart';
import 'netease_service.dart';
import 'storage_service.dart';

class DownloadManager extends ChangeNotifier {
  final NeteaseService _neteaseService;
  final Dio _downloadDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(minutes: 5),
      headers: {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        'Referer': 'https://music.163.com/',
      },
    ),
  );

  final List<DownloadTask> _tasks = [];
  List<DownloadTask> get tasks => List.unmodifiable(_tasks);

  DownloadManager({NeteaseService? neteaseService})
      : _neteaseService = neteaseService ?? NeteaseService();

  /// Enqueue and start downloading a song
  Future<DownloadTask> enqueue({
    required Song song,
    required String targetFormat,
    required bool downloadCover,
    required bool downloadInfoTxt,
    String? cookies,
    String preferredQuality = 'lossless',
  }) async {
    final task = DownloadTask(
      taskId: const Uuid().v4(),
      song: song,
      targetFormat: targetFormat.toLowerCase(),
      downloadCover: downloadCover,
      downloadInfoTxt: downloadInfoTxt,
      status: TaskStatus.pending,
      statusMessage: 'Queueing...',
    );

    _tasks.insert(0, task);
    notifyListeners();

    // Start download process in background
    _processTask(task, cookies: cookies, preferredQuality: preferredQuality);
    return task;
  }

  Future<void> _processTask(
    DownloadTask task, {
    String? cookies,
    String preferredQuality = 'lossless',
  }) async {
    try {
      // 1. Request permissions on Android
      task.status = TaskStatus.downloading;
      task.statusMessage = 'Requesting storage permission...';
      notifyListeners();

      final hasPermission = await StorageService.requestStoragePermissions();
      if (!hasPermission && Platform.isAndroid) {
        throw Exception('Storage permission was denied');
      }

      // 2. Prepare directories
      task.statusMessage = 'Preparing directory...';
      notifyListeners();

      final songDir = await StorageService.getSongDir(task.song);
      task.folderPath = songDir.path;

      // 3. Resolve true cover URL if missing or placeholder
      String coverUrl = task.song.picUrl;
      if (coverUrl.isEmpty || coverUrl.contains('5639395138885805')) {
        try {
          final detail = await _neteaseService.getSongDetail(task.song.id);
          if (detail != null && detail.picUrl.isNotEmpty) {
            coverUrl = detail.picUrl;
          }
        } catch (_) {}
      }
      coverUrl = Song.ensureHttps(coverUrl);

      // Download Cover if selected
      if (task.downloadCover && coverUrl.isNotEmpty) {
        task.statusMessage = 'Downloading cover...';
        notifyListeners();
        final coverPath = StorageService.getCoverPath(songDir);
        try {
          await _downloadDio.download(
            coverUrl,
            coverPath,
            options: Options(
              responseType: ResponseType.bytes,
              headers: {
                'User-Agent':
                    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
                'Referer': 'https://music.163.com/',
              },
            ),
          );
        } catch (e) {
          debugPrint('Cover download failed: $e');
        }
      }

      // 4. Write Song Name / Metadata .txt if selected
      if (task.downloadInfoTxt) {
        task.statusMessage = 'Writing song info text...';
        notifyListeners();
        try {
          await StorageService.writeSongInfoTxt(songDir, task.song);
        } catch (e) {
          debugPrint('Info txt write failed: $e');
        }
      }

      // 5. Resolve audio download link
      task.statusMessage = 'Resolving audio link...';
      notifyListeners();

      final audioResult = await _neteaseService.resolveAudioUrl(
        task.song,
        cookies: cookies,
        level: preferredQuality,
      );

      final finalTargetAudioPath = StorageService.getTargetAudioPath(
        songDir,
        task.song,
        task.targetFormat,
      );

      // Determine downloaded stream format
      final sourceFormat = audioResult.format.toLowerCase();
      final requiresConversion = sourceFormat != task.targetFormat;

      // Temporary file path for raw audio if conversion is needed
      final downloadDestinationPath = requiresConversion
          ? p.join(songDir.path, 'temp_raw_${task.song.id}.$sourceFormat')
          : finalTargetAudioPath;

      task.statusMessage = 'Downloading audio stream...';
      notifyListeners();

      // Download audio stream with progress reporting
      await _downloadDio.download(
        audioResult.url,
        downloadDestinationPath,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            task.progress = received / total;
            final mbReceived = (received / (1024 * 1024)).toStringAsFixed(1);
            final mbTotal = (total / (1024 * 1024)).toStringAsFixed(1);
            task.statusMessage =
                'Downloading: $mbReceived MB / $mbTotal MB (${(task.progress * 100).toInt()}%)';
            notifyListeners();
          }
        },
      );

      // 6. Handle automatic format conversion
      if (requiresConversion) {
        task.status = TaskStatus.converting;
        task.statusMessage = 'Converting to ${task.targetFormat.toUpperCase()}...';
        notifyListeners();

        try {
          await AudioConverterService.convert(
            sourcePath: downloadDestinationPath,
            targetPath: finalTargetAudioPath,
            targetFormat: task.targetFormat,
          );
        } catch (convErr) {
          debugPrint('Audio conversion failed: $convErr');
          // If conversion fails (e.g. ffmpeg missing or unsupported codec), safely preserve the downloaded file
          final rawFile = File(downloadDestinationPath);
          final safeName = StorageService.sanitizeFileName(task.song.name);
          final preservedPath = p.join(songDir.path, '$safeName.$sourceFormat');
          if (await rawFile.exists()) {
            await rawFile.rename(preservedPath);
            task.audioFilePath = preservedPath;
            task.status = TaskStatus.completed;
            task.progress = 1.0;
            task.statusMessage =
                'Completed (Saved as original ${sourceFormat.toUpperCase()} format)';
            notifyListeners();
            return;
          }
          rethrow;
        }
      }

      task.audioFilePath = finalTargetAudioPath;
      task.status = TaskStatus.completed;
      task.progress = 1.0;
      task.statusMessage = 'Download completed!';
      notifyListeners();
    } catch (e) {
      task.status = TaskStatus.failed;
      task.errorMessage = e.toString();
      task.statusMessage = 'Failed: ${e.toString()}';
      notifyListeners();
    }
  }

  void removeTask(String taskId) {
    _tasks.removeWhere((t) => t.taskId == taskId);
    notifyListeners();
  }

  void clearCompleted() {
    _tasks.removeWhere((t) => t.status == TaskStatus.completed);
    notifyListeners();
  }
}
