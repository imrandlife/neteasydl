import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/netease_service.dart';
import '../../services/storage_service.dart';
import '../widgets/qr_login_dialog.dart';

class SettingsScreen extends StatelessWidget {
  final NeteaseService neteaseService;

  const SettingsScreen({super.key, required this.neteaseService});

  static const List<Color> _accentColors = [
    Color(0xFFD32F2F), // Netease Red (Default)
    Color(0xFF1976D2), // Blue
    Color(0xFF6750A4), // Deep Purple
    Color(0xFF00897B), // Teal
    Color(0xFF388E3C), // Green
    Color(0xFFE64A19), // Deep Orange
    Color(0xFFE91E63), // Pink
    Color(0xFF455A64), // Blue Grey
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = context.watch<SettingsProvider>();
    final profile = settings.userProfile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          // Account Card
          _buildAccountCard(context, theme, settings, profile),
          const SizedBox(height: 16),

          // Appearance & Theme Section
          _buildSectionHeader(theme, 'Appearance & Theme'),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    title: const Text('Theme Mode'),
                    subtitle: Text(_themeModeLabel(settings.themeMode)),
                    trailing: DropdownButton<ThemeMode>(
                      value: settings.themeMode,
                      underline: const SizedBox(),
                      items: const [
                        DropdownMenuItem(
                          value: ThemeMode.system,
                          child: Text('System Default'),
                        ),
                        DropdownMenuItem(
                          value: ThemeMode.light,
                          child: Text('Light Mode'),
                        ),
                        DropdownMenuItem(
                          value: ThemeMode.dark,
                          child: Text('Dark Mode'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          settings.setThemeMode(val);
                        }
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Theme Accent Color',
                          style: TextStyle(fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: _accentColors.map((color) {
                            final isSelected = settings.themeColor.toARGB32() == color.toARGB32();
                            return GestureDetector(
                              onTap: () => settings.setThemeColor(color),
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected ? Colors.white : Colors.transparent,
                                    width: 3,
                                  ),
                                  boxShadow: [
                                    if (isSelected)
                                      BoxShadow(
                                        color: color.withValues(alpha: 0.6),
                                        blurRadius: 8,
                                        spreadRadius: 2,
                                      ),
                                  ],
                                ),
                                child: isSelected
                                    ? const Icon(Icons.check, size: 20, color: Colors.white)
                                    : null,
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Download Settings
          _buildSectionHeader(theme, 'Download Preferences'),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  ListTile(
                    title: const Text('Default Audio Format'),
                    subtitle: Text('Currently set to: ${settings.targetFormat.toUpperCase()}'),
                    trailing: DropdownButton<String>(
                      value: settings.targetFormat,
                      underline: const SizedBox(),
                      items: const [
                        DropdownMenuItem(value: 'mp3', child: Text('MP3')),
                        DropdownMenuItem(value: 'wav', child: Text('WAV')),
                        DropdownMenuItem(value: 'flac', child: Text('FLAC')),
                        DropdownMenuItem(value: 'aac', child: Text('AAC')),
                        DropdownMenuItem(value: 'ogg', child: Text('OGG')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          settings.setTargetFormat(val);
                        }
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Download Album Cover'),
                    subtitle: const Text('Saves cover.jpg in the song folder'),
                    value: settings.downloadCover,
                    onChanged: (val) => settings.setDownloadCover(val),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Download Song Name (.txt)'),
                    subtitle: const Text('Saves metadata and title in {song_name}.txt'),
                    value: settings.downloadInfoTxt,
                    onChanged: (val) => settings.setDownloadInfoTxt(val),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: const Text('Preferred VIP Audio Quality'),
                    subtitle: Text(
                      'Used when logged in with VIP: ${_qualityLabel(settings.preferredQuality)}',
                    ),
                    trailing: DropdownButton<String>(
                      value: settings.preferredQuality,
                      underline: const SizedBox(),
                      items: const [
                        DropdownMenuItem(value: 'standard', child: Text('Standard (128k)')),
                        DropdownMenuItem(value: 'higher', child: Text('Higher (192k)')),
                        DropdownMenuItem(value: 'exhigh', child: Text('ExHigh (320k)')),
                        DropdownMenuItem(value: 'lossless', child: Text('Lossless (FLAC)')),
                        DropdownMenuItem(value: 'hires', child: Text('Hi-Res')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          settings.setPreferredQuality(val);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Storage & Path
          _buildSectionHeader(theme, 'Download Directory'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.folder_special),
              title: const Text('Downloads/neteasydl'),
              subtitle: const Text(
                'Each song is saved to its own folder: {song_name}-{song_id}/',
                style: TextStyle(fontSize: 12),
              ),
              trailing: IconButton(
                tooltip: 'Open Downloads Folder',
                icon: const Icon(Icons.open_in_new),
                onPressed: () => _openBaseDir(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountCard(
    BuildContext context,
    ThemeData theme,
    SettingsProvider settings,
    dynamic profile,
  ) {
    if (settings.isLoggedIn && profile != null) {
      return Card(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundImage:
                    profile.avatarUrl.isNotEmpty ? NetworkImage(profile.avatarUrl) : null,
                child: profile.avatarUrl.isEmpty ? const Icon(Icons.person) : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            profile.nickname,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (profile.isVip)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFD4AF37), Color(0xFFFFD700)],
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.workspace_premium, size: 12, color: Colors.black),
                                SizedBox(width: 3),
                                Text(
                                  'VIP MEMBER',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.black,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profile.isVip
                          ? 'VIP Membership active • Lossless & VIP downloads enabled'
                          : 'Logged in as Standard User',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Log Out',
                icon: const Icon(Icons.logout),
                onPressed: () => settings.logout(),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Icon(Icons.account_circle_outlined, size: 48, color: Colors.grey),
            const SizedBox(height: 8),
            const Text(
              'Not Logged In',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 4),
            const Text(
              'Scan a QR code to log in with your Netease account to access your playlists and download VIP songs.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.qr_code),
              label: const Text('Login with QR Code'),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => QrLoginDialog(neteaseService: neteaseService),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(ThemeData theme, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }

  String _themeModeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light Mode';
      case ThemeMode.dark:
        return 'Dark Mode';
      case ThemeMode.system:
        return 'System Default';
    }
  }

  String _qualityLabel(String q) {
    switch (q) {
      case 'standard':
        return 'Standard (128k)';
      case 'higher':
        return 'Higher (192k)';
      case 'exhigh':
        return 'ExHigh (320k)';
      case 'lossless':
        return 'Lossless (FLAC)';
      case 'hires':
        return 'Hi-Res';
      default:
        return q;
    }
  }

  void _openBaseDir(BuildContext context) async {
    final dir = await StorageService.getNeteasydlDir();
    if (Platform.isWindows) {
      try {
        await Process.run('explorer.exe', [dir.path]);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to open explorer: $e')),
          );
        }
      }
    } else {
      await Clipboard.setData(ClipboardData(text: dir.path));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download directory:\n${dir.path}')),
        );
      }
    }
  }
}
