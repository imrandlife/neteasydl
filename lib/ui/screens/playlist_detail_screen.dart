import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/playlist.dart';
import '../../models/song.dart';
import '../../providers/music_player_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/download_manager.dart';
import '../../services/netease_service.dart';
import '../widgets/download_dialog.dart';

class PlaylistDetailScreen extends StatefulWidget {
  final NeteasePlaylist playlist;
  final NeteaseService neteaseService;

  const PlaylistDetailScreen({
    super.key,
    required this.playlist,
    required this.neteaseService,
  });

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  List<Song> _tracks = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchTracks();
  }

  Future<void> _fetchTracks() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final cookies = context.read<SettingsProvider>().cookies;
      final tracks = await widget.neteaseService.getPlaylistTracks(
        widget.playlist.id,
        cookies: cookies,
      );
      setState(() {
        _tracks = tracks;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  void _downloadAll() async {
    final settings = context.read<SettingsProvider>();
    final downloadManager = context.read<DownloadManager>();

    if (_tracks.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Download All Songs?'),
        content: Text(
          'Queue ${_tracks.length} songs for download in ${settings.targetFormat.toUpperCase()} format?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Download All'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      for (final song in _tracks) {
        await downloadManager.enqueue(
          song: song,
          targetFormat: settings.targetFormat,
          downloadCover: settings.downloadCover,
          downloadInfoTxt: settings.downloadInfoTxt,
          cookies: settings.cookies,
          preferredQuality: settings.preferredQuality,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Added ${_tracks.length} songs to download queue!'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final playerProvider = context.watch<MusicPlayerProvider>();
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.playlist.name),
        actions: [
          if (_tracks.isNotEmpty)
            IconButton(
              tooltip: 'Download All',
              icon: const Icon(Icons.download_for_offline),
              onPressed: _downloadAll,
            ),
        ],
      ),
      body: _buildBody(theme, playerProvider, settings),
    );
  }

  Widget _buildBody(
    ThemeData theme,
    MusicPlayerProvider playerProvider,
    SettingsProvider settings,
  ) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 12),
              Text('Error Loading Playlist', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
                onPressed: _fetchTracks,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        // Playlist Header Card
        Container(
          padding: const EdgeInsets.all(16),
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: widget.playlist.coverImgUrl.isNotEmpty
                    ? Image.network(
                        widget.playlist.coverImgUrl,
                        width: 80,
                        height: 80,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _fallbackCover(),
                      )
                    : _fallbackCover(),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.playlist.name,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_tracks.length} songs',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      icon: const Icon(Icons.download, size: 18),
                      label: const Text('Download All'),
                      onPressed: _downloadAll,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const Divider(height: 1),

        // Tracks List
        Expanded(
          child: ListView.separated(
            itemCount: _tracks.length,
            separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
            itemBuilder: (context, index) {
              final song = _tracks[index];
              final isThisSongPlaying = playerProvider.currentSong?.id == song.id;

              return ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: song.picUrl.isNotEmpty
                      ? Image.network(
                          song.picUrl,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _fallbackCover(),
                        )
                      : _fallbackCover(),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        song.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: isThisSongPlaying ? FontWeight.bold : FontWeight.w500,
                          color: isThisSongPlaying ? theme.colorScheme.primary : null,
                        ),
                      ),
                    ),
                    if (song.isVip)
                      Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade700,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'VIP',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                subtitle: Text(
                  '${song.artist} • ${song.durationString}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Play Preview',
                      icon: Icon(
                        (isThisSongPlaying && playerProvider.isPlaying)
                            ? Icons.pause_circle_outline
                            : Icons.play_circle_outline,
                        color: isThisSongPlaying ? theme.colorScheme.primary : null,
                      ),
                      onPressed: () {
                        if (isThisSongPlaying) {
                          playerProvider.togglePlayPause();
                        } else {
                          playerProvider.playSong(song, cookies: settings.cookies);
                        }
                      },
                    ),
                    IconButton(
                      tooltip: 'Download',
                      icon: const Icon(Icons.download_for_offline_outlined),
                      onPressed: () => DownloadDialog.show(context, song),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _fallbackCover() {
    return Container(
      width: 48,
      height: 48,
      color: Colors.grey.shade300,
      child: const Icon(Icons.music_note, color: Colors.grey),
    );
  }
}
