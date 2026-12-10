import 'dart:async';
import 'dart:io';

import 'package:just_audio/just_audio.dart';

/// 极简音频回放服务（封装 just_audio，并对无实体音频的内置示例记录提供平滑虚拟进度回放）
class AudioPlayerService {
  AudioPlayerService({AudioPlayer? player}) : _player = player;

  AudioPlayer? _player;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration?>? _durSub;

  Timer? _virtualTimer;
  bool _usingVirtual = false;
  bool _isPlaying = false;
  double _speed = 1.0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  static const List<double> supportedSpeeds = <double>[1.0, 1.5, 2.0];

  final StreamController<AudioPlaybackSnapshot> _snapshotCtrl =
      StreamController<AudioPlaybackSnapshot>.broadcast();

  Stream<AudioPlaybackSnapshot> get snapshotStream => _snapshotCtrl.stream;

  AudioPlaybackSnapshot get currentSnapshot => AudioPlaybackSnapshot(
        isPlaying: _isPlaying,
        position: _position,
        duration: _duration,
        speed: _speed,
      );

  Future<void> load({
    required String audioPath,
    required int fallbackDurationSec,
  }) async {
    await stop();
    _position = Duration.zero;
    _duration = Duration(seconds: fallbackDurationSec.clamp(0, 86400));
    _speed = 1.0;

    final bool hasRealFile =
        audioPath.isNotEmpty && File(audioPath).existsSync();

    if (!hasRealFile) {
      _usingVirtual = true;
      _emit();
      return;
    }

    _usingVirtual = false;
    _player ??= AudioPlayer();
    await _attachRealPlayerListeners();
    final Duration? loadedDuration = await _player!.setFilePath(audioPath);
    if (loadedDuration != null && loadedDuration.inMilliseconds > 0) {
      _duration = loadedDuration;
    }
    await _player!.setSpeed(_speed);
    _emit();
  }

  Future<void> _attachRealPlayerListeners() async {
    await _posSub?.cancel();
    await _stateSub?.cancel();
    await _durSub?.cancel();

    final AudioPlayer p = _player!;
    _posSub = p.positionStream.listen((Duration pos) {
      _position = pos;
      _emit();
    });
    _durSub = p.durationStream.listen((Duration? dur) {
      if (dur != null && dur.inMilliseconds > 0) {
        _duration = dur;
        _emit();
      }
    });
    _stateSub = p.playerStateStream.listen((PlayerState st) {
      if (st.processingState == ProcessingState.completed) {
        _isPlaying = false;
        _position = _duration;
        p.pause();
        p.seek(Duration.zero);
        _position = Duration.zero;
      } else {
        _isPlaying = st.playing;
      }
      _emit();
    });
  }

  Future<void> togglePlayPause() async {
    if (_isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> play() async {
    if (_usingVirtual) {
      if (_position >= _duration && _duration > Duration.zero) {
        _position = Duration.zero;
      }
      _isPlaying = true;
      _startVirtualTicker();
      _emit();
      return;
    }
    _isPlaying = true;
    _emit();
    await _player?.play();
  }

  Future<void> pause() async {
    _isPlaying = false;
    if (_usingVirtual) {
      _virtualTimer?.cancel();
      _emit();
      return;
    }
    await _player?.pause();
    _emit();
  }

  Future<void> seek(Duration target) async {
    final Duration clamped = target < Duration.zero
        ? Duration.zero
        : (target > _duration && _duration > Duration.zero ? _duration : target);
    _position = clamped;
    if (!_usingVirtual) {
      await _player?.seek(clamped);
    }
    _emit();
  }

  Future<double> cycleSpeed() async {
    final int idx = supportedSpeeds.indexOf(_speed);
    _speed = supportedSpeeds[(idx + 1) % supportedSpeeds.length];
    if (!_usingVirtual) {
      await _player?.setSpeed(_speed);
    }
    _emit();
    return _speed;
  }

  void _startVirtualTicker() {
    _virtualTimer?.cancel();
    _virtualTimer = Timer.periodic(const Duration(milliseconds: 200), (Timer t) {
      if (!_isPlaying) {
        t.cancel();
        return;
      }
      final int deltaMs = (200 * _speed).round();
      final Duration next = _position + Duration(milliseconds: deltaMs);
      if (_duration > Duration.zero && next >= _duration) {
        _position = Duration.zero;
        _isPlaying = false;
        t.cancel();
      } else {
        _position = next;
      }
      _emit();
    });
  }

  Future<void> stop() async {
    _virtualTimer?.cancel();
    _virtualTimer = null;
    _isPlaying = false;
    if (!_usingVirtual && _player != null) {
      try {
        await _player!.stop();
      } catch (_) {}
    }
    _emit();
  }

  void _emit() {
    if (!_snapshotCtrl.isClosed) {
      _snapshotCtrl.add(currentSnapshot);
    }
  }

  Future<void> dispose() async {
    await stop();
    await _posSub?.cancel();
    await _stateSub?.cancel();
    await _durSub?.cancel();
    await _player?.dispose();
    await _snapshotCtrl.close();
  }
}

class AudioPlaybackSnapshot {
  const AudioPlaybackSnapshot({
    required this.isPlaying,
    required this.position,
    required this.duration,
    required this.speed,
  });

  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final double speed;

  double get progress {
    if (duration.inMilliseconds <= 0) {
      return 0.0;
    }
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }
}
