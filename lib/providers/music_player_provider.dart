import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import '../models/song.dart';
import '../services/netease_service.dart';

class MusicPlayerProvider extends ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();
  final NeteaseService _neteaseService;

  Song? _currentSong;
  bool _isLoading = false;
  String? _errorMessage;

  StreamSubscription? _playerStateSubscription;
  StreamSubscription? _positionSubscription;
  StreamSubscription? _durationSubscription;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  Song? get currentSong => _currentSong;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  Duration get position => _position;
  Duration get duration => _duration;
  bool get isPlaying => _player.state == PlayerState.playing;

  MusicPlayerProvider({NeteaseService? neteaseService})
      : _neteaseService = neteaseService ?? NeteaseService() {
    _initStreams();
  }

  void _initStreams() {
    _playerStateSubscription = _player.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.playing || state == PlayerState.paused) {
        _isLoading = false;
      }
      if (state == PlayerState.completed) {
        _position = Duration.zero;
      }
      notifyListeners();
    });

    _positionSubscription = _player.onPositionChanged.listen((pos) {
      _position = pos;
      if (_isLoading && pos > Duration.zero) {
        _isLoading = false;
      }
      notifyListeners();
    });

    _durationSubscription = _player.onDurationChanged.listen((dur) {
      if (dur > Duration.zero) {
        _duration = dur;
        _isLoading = false;
        notifyListeners();
      }
    });
  }

  /// Play a song preview or stream
  Future<void> playSong(Song song, {String? cookies}) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      _currentSong = song;
      _position = Duration.zero;
      _duration = Duration(milliseconds: song.durationMs);
      notifyListeners();

      // Resolve audio stream URL with direct CDN target
      final audioResult = await _neteaseService.resolveAudioUrl(
        song,
        cookies: cookies,
        level: song.isVip ? 'exhigh' : 'standard', // Use exhigh for VIP songs to get full length stream
      );

      await _player.stop();
      await _player.setSource(UrlSource(audioResult.url));
      await _player.resume();

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<void> togglePlayPause() async {
    if (_player.state == PlayerState.playing) {
      await _player.pause();
    } else {
      await _player.resume();
    }
    notifyListeners();
  }

  Future<void> seek(Duration position) async {
    _position = position;
    notifyListeners();
    await _player.seek(position);
  }

  Future<void> stop() async {
    await _player.stop();
    _currentSong = null;
    _position = Duration.zero;
    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _playerStateSubscription?.cancel();
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _player.dispose();
    super.dispose();
  }
}
