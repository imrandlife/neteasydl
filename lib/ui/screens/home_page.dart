import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/download_task.dart';
import '../../providers/settings_provider.dart';
import '../../services/download_manager.dart';
import '../../services/netease_service.dart';
import '../../services/share_intent_service.dart';
import '../widgets/audio_player_bar.dart';
import 'downloads_screen.dart';
import 'playlists_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';

class HomePage extends StatefulWidget {
  final NeteaseService neteaseService;

  const HomePage({super.key, required this.neteaseService});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  ShareIntentService? _shareIntentService;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initShareService();
    });
  }

  void _initShareService() {
    final downloadManager = context.read<DownloadManager>();
    final settings = context.read<SettingsProvider>();

    _shareIntentService = ShareIntentService(
      neteaseService: widget.neteaseService,
      downloadManager: downloadManager,
      settingsProvider: settings,
    );

    _shareIntentService!.onAutoDownloadTriggered = (song) {
      if (!mounted) return;
      setState(() => _currentIndex = 2); // Switch to Downloads tab
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Auto-downloading "${song.name}" from share link!'),
          duration: const Duration(seconds: 4),
        ),
      );
    };

    _shareIntentService!.init();
  }

  @override
  void dispose() {
    _shareIntentService?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final downloadManager = context.watch<DownloadManager>();
    final activeCount = downloadManager.tasks
        .where((t) =>
            t.status == TaskStatus.pending ||
            t.status == TaskStatus.downloading ||
            t.status == TaskStatus.converting)
        .length;

    final pages = [
      SearchScreen(neteaseService: widget.neteaseService),
      PlaylistsScreen(neteaseService: widget.neteaseService),
      const DownloadsScreen(),
      SettingsScreen(neteaseService: widget.neteaseService),
    ];

    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(
            index: _currentIndex,
            children: pages,
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AudioPlayerBar(),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search),
            label: 'Search',
          ),
          const NavigationDestination(
            icon: Icon(Icons.library_music_outlined),
            selectedIcon: Icon(Icons.library_music),
            label: 'Library',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: activeCount > 0,
              label: Text('$activeCount'),
              child: const Icon(Icons.download_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: activeCount > 0,
              label: Text('$activeCount'),
              child: const Icon(Icons.download),
            ),
            label: 'Downloads',
          ),
          const NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
