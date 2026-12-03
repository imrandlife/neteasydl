import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import '../models/song.dart';
import '../providers/settings_provider.dart';
import 'download_manager.dart';
import 'netease_service.dart';

class ShareIntentService {
  final NeteaseService neteaseService;
  final DownloadManager downloadManager;
  final SettingsProvider settingsProvider;

  StreamSubscription? _intentSub;
  Function(Song song)? onAutoDownloadTriggered;

  ShareIntentService({
    required this.neteaseService,
    required this.downloadManager,
    required this.settingsProvider,
  });

  void init() {
    if (!Platform.isAndroid) return;

    // Listen to shared content while app is open / in background
    _intentSub = ReceiveSharingIntent.instance.getMediaStream().listen((value) {
      if (value.isNotEmpty) {
        for (final item in value) {
          _handleSharedText(item.path);
        }
      }
    }, onError: (err) {
      debugPrint('Share intent error: $err');
    });

    // Check for shared content that opened the app from cold start
    ReceiveSharingIntent.instance.getInitialMedia().then((value) {
      if (value.isNotEmpty) {
        for (final item in value) {
          _handleSharedText(item.path);
        }
        ReceiveSharingIntent.instance.reset();
      }
    });
  }

  Future<void> _handleSharedText(String text) async {
    if (text.isEmpty) return;
    debugPrint('Received shared text: $text');

    final song = await neteaseService.parseSharedText(text);
    if (song != null) {
      debugPrint('Recognized song from share: ${song.name} (${song.id})');

      // Auto-trigger download
      await downloadManager.enqueue(
        song: song,
        targetFormat: settingsProvider.targetFormat,
        downloadCover: settingsProvider.downloadCover,
        downloadInfoTxt: settingsProvider.downloadInfoTxt,
        cookies: settingsProvider.cookies,
        preferredQuality: settingsProvider.preferredQuality,
      );

      if (onAutoDownloadTriggered != null) {
        onAutoDownloadTriggered!(song);
      }
    }
  }

  void dispose() {
    _intentSub?.cancel();
  }
}
