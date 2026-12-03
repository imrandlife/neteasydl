import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/music_player_provider.dart';

class AudioPlayerBar extends StatefulWidget {
  const AudioPlayerBar({super.key});

  @override
  State<AudioPlayerBar> createState() => _AudioPlayerBarState();
}

class _AudioPlayerBarState extends State<AudioPlayerBar> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final player = context.watch<MusicPlayerProvider>();
    final song = player.currentSong;

    if (song == null) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final duration = player.duration.inMilliseconds > 0
        ? player.duration
        : Duration(milliseconds: song.durationMs);
    final position = player.position;

    final maxMs = duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 1.0;
    final currentMs = (_dragValue ?? position.inMilliseconds.toDouble()).clamp(0.0, maxMs);

    final displayTime = _dragValue != null
        ? Duration(milliseconds: _dragValue!.round())
        : position;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Draggable progress slider along the top
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3.5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
              thumbColor: theme.colorScheme.primary,
              activeTrackColor: theme.colorScheme.primary,
              inactiveTrackColor: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.2),
              trackShape: const RectangularSliderTrackShape(),
            ),
            child: SizedBox(
              height: 18,
              child: Slider(
                value: currentMs,
                min: 0.0,
                max: maxMs,
                onChanged: (val) {
                  setState(() {
                    _dragValue = val;
                  });
                },
                onChangeEnd: (val) {
                  player.seek(Duration(milliseconds: val.round()));
                  setState(() {
                    _dragValue = null;
                  });
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
            child: Row(
              children: [
                // Album Art
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: song.picUrl.isNotEmpty
                      ? Image.network(
                          song.picUrl,
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _buildFallbackArt(theme),
                        )
                      : _buildFallbackArt(theme),
                ),
                const SizedBox(width: 12),
                // Song Title & Artist & Time
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        song.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${song.artist} • ${_formatDuration(displayTime)} / ${_formatDuration(duration)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                // Play / Pause / Loading
                if (player.isLoading)
                  const SizedBox(
                    width: 34,
                    height: 34,
                    child: Padding(
                      padding: EdgeInsets.all(6),
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                  )
                else
                  IconButton(
                    icon: Icon(
                      player.isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
                      size: 34,
                      color: theme.colorScheme.primary,
                    ),
                    onPressed: () => player.togglePlayPause(),
                  ),
                // Close button
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => player.stop(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackArt(ThemeData theme) {
    return Container(
      width: 44,
      height: 44,
      color: theme.colorScheme.primaryContainer,
      child: Icon(Icons.music_note, color: theme.colorScheme.primary),
    );
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}
