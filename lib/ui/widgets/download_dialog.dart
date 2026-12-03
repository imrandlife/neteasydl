import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/song.dart';
import '../../providers/settings_provider.dart';
import '../../services/download_manager.dart';

class DownloadDialog extends StatefulWidget {
  final Song song;

  const DownloadDialog({super.key, required this.song});

  static Future<void> show(BuildContext context, Song song) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DownloadDialog(song: song),
    );
  }

  @override
  State<DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<DownloadDialog> {
  late String _format;
  late bool _downloadCover;
  late bool _downloadInfoTxt;

  final List<String> _supportedFormats = ['mp3', 'wav', 'flac', 'aac', 'ogg'];

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    _format = settings.targetFormat;
    _downloadCover = settings.downloadCover;
    _downloadInfoTxt = settings.downloadInfoTxt;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = context.watch<SettingsProvider>();
    final song = widget.song;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: song.picUrl.isNotEmpty
                    ? Image.network(
                        song.picUrl,
                        width: 50,
                        height: 50,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _fallbackThumb(theme),
                      )
                    : _fallbackThumb(theme),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      song.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${song.artist} • ${song.album}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (song.isVip)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade700,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'VIP',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Target Audio Format',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _supportedFormats.map((fmt) {
                final isSelected = _format.toLowerCase() == fmt;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(fmt.toUpperCase()),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _format = fmt);
                      }
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Download Album Cover (cover.jpg)'),
            value: _downloadCover,
            onChanged: (val) => setState(() => _downloadCover = val),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Download Song Name (.txt)'),
            subtitle: const Text('Includes song name, artist, album, and ID in .txt'),
            value: _downloadInfoTxt,
            onChanged: (val) => setState(() => _downloadInfoTxt = val),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.download),
              label: Text('Download ${_format.toUpperCase()}'),
              onPressed: () async {
                Navigator.of(context).pop();
                final downloadManager = context.read<DownloadManager>();

                await downloadManager.enqueue(
                  song: song,
                  targetFormat: _format,
                  downloadCover: _downloadCover,
                  downloadInfoTxt: _downloadInfoTxt,
                  cookies: settings.cookies,
                  preferredQuality: settings.preferredQuality,
                );

                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Downloading "${song.name}" in ${_format.toUpperCase()}'),
                      action: SnackBarAction(
                        label: 'View',
                        onPressed: () {
                          // Handled in root navigation
                        },
                      ),
                    ),
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallbackThumb(ThemeData theme) {
    return Container(
      width: 50,
      height: 50,
      color: theme.colorScheme.primaryContainer,
      child: Icon(Icons.music_note, color: theme.colorScheme.primary),
    );
  }
}
