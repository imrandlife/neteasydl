import 'song.dart';

enum TaskStatus {
  pending,
  downloading,
  converting,
  completed,
  failed,
  cancelled,
}

class DownloadTask {
  final String taskId;
  final Song song;
  final String targetFormat; // 'mp3', 'wav', 'flac', 'aac', 'ogg'
  final bool downloadCover;
  final bool downloadInfoTxt;

  TaskStatus status;
  double progress; // 0.0 to 1.0
  String statusMessage;
  String? audioFilePath;
  String? folderPath;
  String? errorMessage;
  DateTime createdAt;

  DownloadTask({
    required this.taskId,
    required this.song,
    required this.targetFormat,
    required this.downloadCover,
    required this.downloadInfoTxt,
    this.status = TaskStatus.pending,
    this.progress = 0.0,
    this.statusMessage = 'Preparing...',
    this.audioFilePath,
    this.folderPath,
    this.errorMessage,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
}
