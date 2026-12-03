import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:neteasydl/models/download_task.dart';
import 'package:neteasydl/services/download_manager.dart';
import 'package:neteasydl/services/netease_service.dart';
import 'package:neteasydl/services/storage_service.dart';
import 'package:path/path.dart' as p;

void main() {
  final runIntegration = Platform.environment['RUN_INTEGRATION_TESTS'] == 'true';

  test(
    'Full Download and WAV Conversion Integration Test',
    () async {
      final neteaseService = NeteaseService();
      final downloadManager = DownloadManager(neteaseService: neteaseService);

      // Search for a real song
      final songs = await neteaseService.search('晴天');
      expect(songs.isNotEmpty, isTrue);
      final song = songs.first;

      final task = await downloadManager.enqueue(
        song: song,
        targetFormat: 'wav',
        downloadCover: true,
        downloadInfoTxt: true,
      );

      // Wait until task reaches completed or failed
      int attempts = 0;
      while ((task.status == TaskStatus.pending ||
              task.status == TaskStatus.downloading ||
              task.status == TaskStatus.converting) &&
          attempts < 40) {
        await Future.delayed(const Duration(seconds: 1));
        attempts++;
      }

      expect(task.status, equals(TaskStatus.completed), reason: task.errorMessage);
      expect(task.folderPath, isNotNull);
      expect(task.audioFilePath, isNotNull);

      final audioFile = File(task.audioFilePath!);
      expect(await audioFile.exists(), isTrue);
      expect(await audioFile.length(), greaterThan(1000));
      expect(task.audioFilePath!.toLowerCase().endsWith('.wav'), isTrue);

      final songDir = Directory(task.folderPath!);
      if (song.picUrl.isNotEmpty) {
        final coverFile = File(StorageService.getCoverPath(songDir));
        expect(await coverFile.exists(), isTrue);
      }

      final txtFile = File(
        p.join(songDir.path, '${StorageService.sanitizeFileName(song.name)}.txt'),
      );
      expect(await txtFile.exists(), isTrue);

      // Clean up test folder
      try {
        if (await songDir.exists()) {
          await songDir.delete(recursive: true);
        }
      } catch (_) {}
    },
    timeout: const Timeout(Duration(minutes: 2)),
    skip: runIntegration
        ? false
        : 'Live network integration test. Set RUN_INTEGRATION_TESTS=true to run.',
  );
}
