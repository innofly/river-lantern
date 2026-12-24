import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart' show protected;

/// 배경음 재생기에서 쓰는 기능만 모았습니다. 테스트에서는 가짜로 바꿔 끼웁니다.
abstract class Ambient {
  Future<void> pause();
  Future<void> resume();
  Future<void> setVolume(double volume);
}

class _PlayerAmbient implements Ambient {
  _PlayerAmbient(this._p);
  final AudioPlayer _p;

  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> resume() => _p.resume();
  @override
  Future<void> setVolume(double volume) => _p.setVolume(volume);
}

/// 효과음과 강물 배경음. 소리 파일은 tool/make_sounds.py로 만듭니다.
class Sfx {
  Sfx({this.muted = false});

  bool muted;
  bool _started = false;
  Future<void>? _loading;
  Ambient? _ambient;
  bool _ambientOn = true;
  static const _ambientVolume = .35;

  static const files = [
    'start.wav', 'hit.wav', 'over.wav', 'best.wav', 'river.wav',
    'graze.wav', 'section.wav', 'combo.wav', 'levelup.wav', 'horn.wav', 'star.wav',
    'bell1.wav', 'bell2.wav', 'bell3.wav', 'chime.wav', 'lamp.wav',
    'coin0.wav', 'coin1.wav', 'coin2.wav', 'coin3.wav',
    'coin4.wav', 'coin5.wav', 'coin6.wav', 'coin7.wav',
  ];

  /// 배경음이 켜져 있어야 하는 상태인지(일시정지 중이면 false).
  bool get ambientOn => _ambientOn;

  double get _volume => muted ? 0 : _ambientVolume;

  /// 첫 터치 때 부릅니다. 웹에서는 사용자가 누른 뒤에만 소리를 낼 수 있습니다.
  /// 불러오기에 실패하면 다음 호출 때 다시 시도합니다.
  Future<void> init() {
    _started = true;
    return _loading ??= _load();
  }

  Future<void> _load() async {
    try {
      await preload();
      final a = await openAmbient(_volume);
      _ambient = a;
      // 불러오는 동안 바뀐 음소거와 일시정지 상태를 다시 맞춥니다.
      await a.setVolume(_volume);
      if (!_ambientOn) await a.pause();
    } catch (_) {
      // 소리를 못 내는 환경이어도 게임은 계속합니다.
      if (_ambient == null) _loading = null;
    }
  }

  /// 효과음 파일을 미리 읽어 둡니다.
  @protected
  Future<void> preload() => FlameAudio.audioCache.loadAll(files);

  /// 강물 소리를 반복 재생으로 엽니다.
  @protected
  Future<Ambient> openAmbient(double volume) async =>
      _PlayerAmbient(await FlameAudio.loop('river.wav', volume: volume));

  void play(String file, {double volume = 1}) {
    if (muted || !_started) return;
    FlameAudio.play(file, volume: volume).catchError((_) => AudioPlayer());
  }

  void setMuted(bool m) {
    muted = m;
    _ambient?.setVolume(_volume);
  }

  void pauseAmbient() {
    _ambientOn = false;
    _ambient?.pause();
  }

  void resumeAmbient() {
    _ambientOn = true;
    _ambient?.resume();
  }
}
