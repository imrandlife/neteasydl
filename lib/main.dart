import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/music_player_provider.dart';
import 'providers/settings_provider.dart';
import 'services/download_manager.dart';
import 'services/netease_service.dart';
import 'ui/screens/home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final neteaseService = NeteaseService();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(
          create: (_) => MusicPlayerProvider(neteaseService: neteaseService),
        ),
        ChangeNotifierProvider(
          create: (_) => DownloadManager(neteaseService: neteaseService),
        ),
      ],
      child: NeteasyDlApp(neteaseService: neteaseService),
    ),
  );
}

class NeteasyDlApp extends StatelessWidget {
  final NeteaseService neteaseService;

  const NeteasyDlApp({super.key, required this.neteaseService});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final accentColor = settings.themeColor;

    return MaterialApp(
      title: 'NetEasyDL',
      debugShowCheckedModeBanner: false,
      themeMode: settings.themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accentColor,
          brightness: Brightness.light,
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accentColor,
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
        ),
      ),
      home: HomePage(neteaseService: neteaseService),
    );
  }
}
