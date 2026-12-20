import 'package:flame_audio/flame_audio.dart';

/// 효과음과 강물 배경음. 소리 파일은 tool/make_sounds.py로 만듭니다.
class Sfx {
  Sfx({this.muted = false});

  bool muted;
  bool _ready = false;
  AudioPlayer? _ambient;
  static const _ambientVolume = .35;

  static const files = [
    'start.wav', 'hit.wav', 'over.wav', 'best.wav', 'river.wav',
    'graze.wav', 'section.wav', 'combo.wav',
    'coin0.wav', 'coin1.wav', 'coin2.wav', 'coin3.wav',
    'coin4.wav', 'coin5.wav', 'coin6.wav', 'coin7.wav',
  ];

  /// 첫 터치 때 부릅니다. 웹에서는 사용자가 누른 뒤에만 소리를 낼 수 있습니다.
  Future<void> init() async {
    if (_ready) return;
    _ready = true;
    try {
      await FlameAudio.audioCache.loadAll(files);
      _ambient = await FlameAudio.loop('river.wav', volume: muted ? 0 : _ambientVolume);
    } catch (_) {
      // 소리를 못 내는 환경이어도 게임은 계속합니다.
    }
  }

  void play(String file, {double volume = 1}) {
    if (muted || !_ready) return;
    FlameAudio.play(file, volume: volume).catchError((_) => AudioPlayer());
  }

  void setMuted(bool m) {
    muted = m;
    _ambient?.setVolume(m ? 0 : _ambientVolume);
  }

  void pauseAmbient() => _ambient?.pause();
  void resumeAmbient() => _ambient?.resume();
}
