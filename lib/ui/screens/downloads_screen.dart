import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/download_task.dart';
import '../../providers/music_player_provider.dart';
import '../../services/download_manager.dart';

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final downloadManager = context.watch<DownloadManager>();
    final allTasks = downloadManager.tasks;

    final activeTasks = allTasks.where((t) =>
        t.status == TaskStatus.pending ||
        t.status == TaskStatus.downloading ||
        t.status == TaskStatus.converting ||
        t.status == TaskStatus.failed).toList();

    final completedTasks = allTasks.where((t) => t.status == TaskStatus.completed).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads'),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'Active (${activeTasks.length})'),
            Tab(text: 'Completed (${completedTasks.length})'),
          ],
        ),
        actions: [
          if (completedTasks.isNotEmpty)
            IconButton(
              tooltip: 'Clear completed list',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () => downloadManager.clearCompleted(),
            ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildActiveList(activeTasks),
          _buildCompletedList(completedTasks),
        ],
      ),
    );
  }

  Widget _buildActiveList(List<DownloadTask> tasks) {
    if (tasks.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.download_done, size: 64, color: Colors.grey),
            SizedBox(height: 12),
            Text('No active downloads in progress'),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: tasks.length,
      itemBuilder: (context, index) {
        final task = tasks[index];
        final isFailed = task.status == TaskStatus.failed;
        final isConverting = task.status == TaskStatus.converting;

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: task.song.picUrl.isNotEmpty
                          ? Image.network(
                              task.song.picUrl,
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => _fallbackCover(),
                            )
                          : _fallbackCover(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.song.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${task.song.artist} • ${task.targetFormat.toUpperCase()}',
                            style: const TextStyle(fontSize: 12, color: Colors.grey),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isFailed
                            ? Colors.red.shade100
                            : (isConverting ? Colors.purple.shade100 : Colors.blue.shade100),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        task.targetFormat.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isFailed
                              ? Colors.red.shade800
                              : (isConverting ? Colors.purple.shade800 : Colors.blue.shade800),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (!isFailed)
                  LinearProgressIndicator(
                    value: isConverting ? null : (task.progress > 0 ? task.progress : null),
                  ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        task.statusMessage,
                        style: TextStyle(
                          fontSize: 12,
                          color: isFailed ? Colors.red : Colors.grey.shade700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        context.read<DownloadManager>().removeTask(task.taskId);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompletedList(List<DownloadTask> tasks) {
    if (tasks.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_open, size: 64, color: Colors.grey),
            SizedBox(height: 12),
            Text('No completed downloads yet'),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: tasks.length,
      itemBuilder: (context, index) {
        final task = tasks[index];

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: ListTile(
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: task.song.picUrl.isNotEmpty
                  ? Image.network(
                      task.song.picUrl,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _fallbackCover(),
                    )
                  : _fallbackCover(),
            ),
            title: Text(
              task.song.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${task.song.artist} • ${task.targetFormat.toUpperCase()}',
                  style: const TextStyle(fontSize: 12),
                ),
                if (task.folderPath != null)
                  Text(
                    task.folderPath!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Open Folder Button
                IconButton(
                  tooltip: 'Open Folder',
                  icon: const Icon(Icons.folder_open),
                  onPressed: () => _openFolder(task.folderPath),
                ),
                // Play Button
                IconButton(
                  tooltip: 'Play',
                  icon: const Icon(Icons.play_arrow),
                  onPressed: () {
                    // Play the song using player provider
                    context.read<MusicPlayerProvider>().playSong(task.song);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _fallbackCover() {
    return Container(
      width: 44,
      height: 44,
      color: Colors.grey.shade300,
      child: const Icon(Icons.music_note, color: Colors.grey),
    );
  }

  void _openFolder(String? folderPath) async {
    if (folderPath == null || folderPath.isEmpty) return;

    if (Platform.isWindows) {
      try {
        await Process.run('explorer.exe', [folderPath]);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to open explorer: $e')),
          );
        }
      }
    } else {
      // Copy path to clipboard on mobile
      await Clipboard.setData(ClipboardData(text: folderPath));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Path copied to clipboard:\n$folderPath'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }
}
