import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/playlist.dart';
import '../../providers/settings_provider.dart';
import '../../services/netease_service.dart';
import '../widgets/qr_login_dialog.dart';
import 'playlist_detail_screen.dart';

class PlaylistsScreen extends StatefulWidget {
  final NeteaseService neteaseService;

  const PlaylistsScreen({super.key, required this.neteaseService});

  @override
  State<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends State<PlaylistsScreen> {
  List<NeteasePlaylist> _playlists = [];
  bool _isLoading = false;
  String? _errorMessage;
  int? _loadedUserId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndAutoLoad();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkAndAutoLoad();
  }

  void _checkAndAutoLoad() {
    if (!mounted) return;
    final settings = context.read<SettingsProvider>();
    if (settings.isLoggedIn && settings.userProfile != null) {
      final currentUserId = settings.userProfile!.userId;
      if (currentUserId != _loadedUserId ||
          (_playlists.isEmpty && !_isLoading && _errorMessage == null)) {
        _loadPlaylists();
      }
    } else if (!settings.isLoggedIn && (_playlists.isNotEmpty || _loadedUserId != null)) {
      setState(() {
        _playlists = [];
        _loadedUserId = null;
      });
    }
  }

  Future<void> _loadPlaylists() async {
    final settings = context.read<SettingsProvider>();
    if (!settings.isLoggedIn || settings.userProfile == null || _isLoading) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final playlists = await widget.neteaseService.getUserPlaylists(
        settings.userProfile!.userId,
        settings.cookies!,
      );
      if (mounted) {
        setState(() {
          _playlists = playlists;
          _loadedUserId = settings.userProfile!.userId;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Library'),
        actions: [
          if (settings.isLoggedIn)
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh),
              onPressed: _loadPlaylists,
            ),
        ],
      ),
      body: !settings.isLoggedIn
          ? _buildNotLoggedIn(theme)
          : _buildPlaylistsContent(theme),
    );
  }

  Widget _buildNotLoggedIn(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.queue_music,
              size: 72,
              color: theme.colorScheme.primary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'Sign In to Access Your Library',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Log in with your Netease account to view and download your Favourite Songs and playlists.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              icon: const Icon(Icons.qr_code),
              label: const Text('Login with QR Code'),
              onPressed: () async {
                final loggedIn = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => QrLoginDialog(neteaseService: widget.neteaseService),
                );
                if (loggedIn == true) {
                  _loadPlaylists();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaylistsContent(ThemeData theme) {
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
              Text('Failed to Load Playlists', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(_errorMessage!, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error)),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
                onPressed: _loadPlaylists,
              ),
            ],
          ),
        ),
      );
    }

    if (_playlists.isEmpty) {
      return const Center(child: Text('No playlists found.'));
    }

    final favoritePlaylist = _playlists.firstWhere(
      (p) => p.isFavorite,
      orElse: () => _playlists.first,
    );

    final otherPlaylists = _playlists.where((p) => p.id != favoritePlaylist.id).toList();

    return RefreshIndicator(
      onRefresh: _loadPlaylists,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Favorite Songs Hero Card
          Card(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.7),
            elevation: 2,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _openPlaylist(favoritePlaylist),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.favorite, color: Colors.white, size: 36),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            favoritePlaylist.name,
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${favoritePlaylist.trackCount} favorite tracks',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),
          Text(
            'Created & Saved Playlists',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 10),

          // Other playlists list
          ...otherPlaylists.map((pl) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: pl.coverImgUrl.isNotEmpty
                        ? Image.network(
                            pl.coverImgUrl,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _fallbackThumb(),
                          )
                        : _fallbackThumb(),
                  ),
                  title: Text(
                    pl.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${pl.trackCount} songs • by ${pl.creatorNickname}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openPlaylist(pl),
                ),
              )),
        ],
      ),
    );
  }

  void _openPlaylist(NeteasePlaylist playlist) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlaylistDetailScreen(
          playlist: playlist,
          neteaseService: widget.neteaseService,
        ),
      ),
    );
  }

  Widget _fallbackThumb() {
    return Container(
      width: 48,
      height: 48,
      color: Colors.grey.shade300,
      child: const Icon(Icons.queue_music, color: Colors.grey),
    );
  }
}
