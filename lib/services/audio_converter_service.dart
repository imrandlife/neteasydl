import 'dart:io';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:path/path.dart' as p;

class AudioConverterService {
  /// Locates the ffmpeg executable on Windows across bundle dir, user path, and standard installs
  static Future<String> findWindowsFfmpeg() async {
    // 1. Check directory of the running executable (e.g. next to neteasydl.exe)
    try {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final alongsideExe = File(p.join(exeDir, 'ffmpeg.exe'));
      if (await alongsideExe.exists()) {
        return alongsideExe.path;
      }
    } catch (_) {}

    // 2. Check current working directory and project directory
    try {
      final currentDirFfmpeg = File(p.join(Directory.current.path, 'ffmpeg.exe'));
      if (await currentDirFfmpeg.exists()) {
        return currentDirFfmpeg.path;
      }
      final windowsDirFfmpeg =
          File(p.join(Directory.current.path, 'windows', 'ffmpeg', 'ffmpeg.exe'));
      if (await windowsDirFfmpeg.exists()) {
        return windowsDirFfmpeg.path;
      }
    } catch (_) {}

    // 3. Check user profile directory (e.g. C:\Users\<name>\ffmpeg\bin\ffmpeg.exe)
    final userProfile = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
    if (userProfile != null) {
      final userPath = File(p.join(userProfile, 'ffmpeg', 'bin', 'ffmpeg.exe'));
      if (await userPath.exists()) {
        return userPath.path;
      }
    }

    // 4. Check common Windows installation locations
    final commonPaths = [
      'C:\\ffmpeg\\bin\\ffmpeg.exe',
      'C:\\Program Files\\ffmpeg\\bin\\ffmpeg.exe',
      'C:\\Program Files (x86)\\ffmpeg\\bin\\ffmpeg.exe',
      'C:\\ProgramData\\chocolatey\\bin\\ffmpeg.exe',
      'D:\\ffmpeg\\bin\\ffmpeg.exe',
    ];
    for (final candidate in commonPaths) {
      if (await File(candidate).exists()) {
        return candidate;
      }
    }

    // 5. Fallback to system PATH
    return 'ffmpeg';
  }

  /// Converts an audio file from sourcePath to targetPath using FFmpeg
  static Future<void> convert({
    required String sourcePath,
    required String targetPath,
    required String targetFormat,
  }) async {
    final format = targetFormat.toLowerCase().replaceAll('.', '');
    final sourceFile = File(sourcePath);
    final targetFile = File(targetPath);

    if (!await sourceFile.exists()) {
      throw Exception('Source audio file does not exist: $sourcePath');
    }

    // If source and target paths are identical, or no conversion needed
    if (sourcePath.toLowerCase() == targetPath.toLowerCase()) {
      return;
    }

    // Build FFmpeg arguments based on requested format
    final List<String> ffmpegArgs = ['-y', '-i', sourcePath];

    switch (format) {
      case 'wav':
        // Standard uncompressed 16-bit PCM WAV
        ffmpegArgs.addAll(['-c:a', 'pcm_s16le']);
        break;
      case 'mp3':
        // High quality 320k MP3
        ffmpegArgs.addAll(['-c:a', 'libmp3lame', '-b:a', '320k']);
        break;
      case 'flac':
        ffmpegArgs.addAll(['-c:a', 'flac']);
        break;
      case 'aac':
        ffmpegArgs.addAll(['-c:a', 'aac', '-b:a', '256k']);
        break;
      case 'ogg':
        ffmpegArgs.addAll(['-c:a', 'libvorbis', '-q:a', '6']);
        break;
      default:
        // Generic copy or default encoder
        break;
    }

    ffmpegArgs.add(targetPath);

    if (Platform.isWindows) {
      final ffmpegBin = await findWindowsFfmpeg();
      // Execute local ffmpeg executable on Windows
      final result = await Process.run(ffmpegBin, ffmpegArgs);
      if (result.exitCode != 0) {
        // Fallback without specifying exact codec in case libmp3lame has different identifier
        final fallback = await Process.run(ffmpegBin, ['-y', '-i', sourcePath, targetPath]);
        if (fallback.exitCode != 0) {
          throw Exception(
            'FFmpeg conversion failed (code ${fallback.exitCode}): ${fallback.stderr}',
          );
        }
      }
    } else if (Platform.isAndroid || Platform.isIOS) {
      // Use FFmpegKit on mobile
      final command = ffmpegArgs.map((arg) => arg.contains(' ') ? '"$arg"' : arg).join(' ');
      final session = await FFmpegKit.execute(command);
      final returnCode = await session.getReturnCode();

      if (!ReturnCode.isSuccess(returnCode)) {
        final failStackTrace = await session.getFailStackTrace();
        throw Exception('Mobile audio conversion failed: $failStackTrace');
      }
    } else {
      // Other platforms fallback
      final result = await Process.run('ffmpeg', ffmpegArgs);
      if (result.exitCode != 0) {
        throw Exception('Audio conversion failed on this platform');
      }
    }

    // Ensure the output file was successfully generated
    if (!await targetFile.exists() || await targetFile.length() == 0) {
      throw Exception('Converted audio file is empty or missing');
    }

    // Clean up temporary source file if different from target
    if (sourcePath != targetPath && await sourceFile.exists()) {
      try {
        await sourceFile.delete();
      } catch (_) {}
    }
  }
}
