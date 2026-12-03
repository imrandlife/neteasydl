import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/song.dart';
import '../../providers/music_player_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/netease_service.dart';
import '../widgets/download_dialog.dart';

class SearchScreen extends StatefulWidget {
  final NeteaseService neteaseService;

  const SearchScreen({super.key, required this.neteaseService});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _linkController = TextEditingController();

  List<Song> _songs = [];
  bool _isLoading = false;
  String? _errorMessage;
  bool _hasSearched = false;

  @override
  void dispose() {
    _searchController.dispose();
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _performSearch([String? query]) async {
    final keyword = (query ?? _searchController.text).trim();
    if (keyword.isEmpty) return;

    if (query != null) {
      _searchController.text = query;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _hasSearched = true;
    });

    try {
      final results = await widget.neteaseService.search(keyword);
      setState(() {
        _songs = results;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _parseAndDownloadLink() async {
    final text = _linkController.text.trim();
    if (text.isEmpty) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final song = await widget.neteaseService.parseSharedText(text);
      setState(() => _isLoading = false);

      if (!mounted) return;

      if (song != null) {
        _linkController.clear();
        DownloadDialog.show(context, song);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not find song from the provided link/text')),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to parse link: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final playerProvider = context.watch<MusicPlayerProvider>();
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('NetEasyDL', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'Paste Share Link',
            icon: const Icon(Icons.link),
            onPressed: _showLinkDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          // Search input bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SearchBar(
              controller: _searchController,
              hintText: 'Search songs, artists, albums...',
              leading: const Icon(Icons.search),
              trailing: [
                if (_searchController.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                  ),
                IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: () => _performSearch(),
                ),
              ],
              onSubmitted: (val) => _performSearch(val),
              onChanged: (_) => setState(() {}),
            ),
          ),

          const Divider(height: 1),

          // Content area
          Expanded(
            child: _buildBody(theme, playerProvider, settings),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    ThemeData theme,
    MusicPlayerProvider playerProvider,
    SettingsProvider settings,
  ) {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Searching music...'),
          ],
        ),
      );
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
              Text(
                'Search Error',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Try Again'),
                onPressed: () => _performSearch(),
              ),
            ],
          ),
        ),
      );
    }

    if (_hasSearched && _songs.isEmpty) {
      return const Center(
        child: Text('No songs found. Try a different query.'),
      );
    }

    if (!_hasSearched) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.library_music_outlined,
              size: 64,
              color: theme.colorScheme.primary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'Search & Download Music',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Search by title, or tap the link icon above to paste a 163cn.tv link',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: _songs.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
      itemBuilder: (context, index) {
        final song = _songs[index];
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
                    errorBuilder: (_, _, _) => _fallbackCover(theme),
                  )
                : _fallbackCover(theme),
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
                    style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          subtitle: Text(
            '${song.artist} • ${song.album.isNotEmpty ? song.album : "Single"} • ${song.durationString}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Play/Pause button
              IconButton(
                tooltip: 'Preview Play',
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
              // Download button
              IconButton(
                tooltip: 'Download',
                icon: const Icon(Icons.download_for_offline_outlined),
                onPressed: () => DownloadDialog.show(context, song),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _fallbackCover(ThemeData theme) {
    return Container(
      width: 48,
      height: 48,
      color: theme.colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.music_note),
    );
  }

  void _showLinkDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Parse Shared Link'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paste a shared link (e.g. https://163cn.tv/xxx or music.163.com/song?id=...) or the full shared text:',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _linkController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'https://163cn.tv/...',
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _parseAndDownloadLink();
            },
            child: const Text('Parse & Download'),
          ),
        ],
      ),
    );
  }
}
