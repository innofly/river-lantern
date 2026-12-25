import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, protected, TargetPlatform;

/// 배경 소리 재생기에서 쓰는 기능만 모았습니다. 테스트에서는 가짜로 바꿔 끼웁니다.
abstract class Ambient {
  Future<void> pause();
  Future<void> resume();
  Future<void> setVolume(double volume);

  /// 처음부터 다시.
  Future<void> rewind();
  Future<void> dispose();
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
  @override
  Future<void> rewind() => _p.seek(Duration.zero);
  @override
  Future<void> dispose() => _p.dispose();
}

/// 아이폰의 무음 스위치를 따르고, 듣고 있던 음악이나 팟캐스트를 끊지 않습니다.
final _context = AudioContext(
  android: const AudioContextAndroid(
    usageType: AndroidUsageType.game,
    contentType: AndroidContentType.sonification,
    audioFocus: AndroidAudioFocus.none,
  ),
  iOS: defaultTargetPlatform == TargetPlatform.iOS
      ? AudioContextIOS(category: AVAudioSessionCategory.ambient)
      : null,
);

/// 구간마다 하나씩 있는 배경음악과 그 곡의 지금 상태.
class _Track {
  Ambient? player;
  bool opening = false, playing = false;

  /// 겹쳐 바뀌는 정도(0 안 들림 ~ 1 다 들림).
  double mix = 0;
}

/// 효과음과 배경음(강물 소리, 구간별 음악). 소리 파일은 tool/make_sounds.py와 tool/make_music.py로 만듭니다.
class Sfx {
  Sfx({bool muted = false, bool? music, bool? effects, this._before = (true, true)})
      : _music = music ?? !muted,
        _effects = effects ?? !muted;

  bool _music, _effects;

  /// 배경음(강물 소리와 음악)을 켰는지, 효과음을 켰는지.
  bool get music => _music;
  bool get effects => _effects;

  /// 둘 다 꺼졌는지. 화면 위 스피커 버튼의 모양입니다.
  bool get muted => !_music && !_effects;

  /// 스피커 버튼으로 끄기 전의 설정. 다시 누르면 이대로 돌아옵니다.
  (bool, bool) _before;
  (bool, bool) get before => _before;

  bool _started = false;
  Future<void>? _loading;
  Ambient? _ambient;
  bool _ambientOn = true, _hidden = false;

  /// 음악은 등불 소리보다 작게, 강물과 음악을 더한 크기는 강물만 있던 때와 비슷하게 맞춘 값입니다.
  static const _riverVolume = .22, _musicVolume = .26;

  /// 구간이 바뀔 때 두 곡이 겹쳐 바뀌는 시간(초)과 한 번에 바꾸는 간격.
  static const crossfade = 3.0;
  static const _step = Duration(milliseconds: 100);

  /// 강물 소리. 반복되는 자리는 물결이 잦아드는 순간이라 튀지 않습니다.
  static const river = 'music/river.mp3';

  static const files = [
    'start.wav', 'hit.wav', 'over.wav', 'best.wav',
    'graze.wav', 'section.wav', 'combo.wav', 'levelup.wav', 'horn.wav', 'star.wav',
    'bell1.wav', 'bell2.wav', 'bell3.wav', 'chime.wav', 'lamp.wav',
    'skip.wav', 'splash.wav', 'leaf.wav', 'rapids.wav', 'whirl.wav',
    'coin0.wav', 'coin1.wav', 'coin2.wav', 'coin3.wav',
    'coin4.wav', 'coin5.wav', 'coin6.wav', 'coin7.wav',
  ];

  /// 구간 순서(theme.dart의 ThemeId)와 같습니다. 필요한 구간에 닿을 때 읽습니다.
  static const songs = ['music/moonlight.mp3', 'music/hanji.mp3', 'music/festival.mp3'];

  final _tracks = [for (final _ in songs) _Track()];
  int _scene = 0;
  Timer? _fader;

  /// 배경음이 켜져 있어야 하는 상태인지(일시정지 중이면 false).
  bool get ambientOn => _ambientOn;

  bool get _audible => _ambientOn && !_hidden;
  double get _volume => _music ? _riverVolume : 0;

  /// 앱을 켜고 화면을 누른 뒤에 부릅니다. 웹에서는 사용자가 누른 뒤에만 소리를 낼 수 있습니다.
  /// 불러오기에 실패하면 다음 호출 때 다시 시도합니다.
  Future<void> init() {
    _started = true;
    return _loading ??= _load();
  }

  Future<void> _load() async {
    try {
      await preload();
      final a = await openAmbient(_volume);
      if (_disposed) return _safe(a.dispose());
      _ambient = a;
      // 불러오는 동안 바뀐 설정과 일시정지 상태를 다시 맞춥니다.
      await a.setVolume(_volume);
      if (!_audible) await a.pause();
      _syncMusic();
    } catch (_) {
      // 소리를 못 내는 환경이어도 게임은 계속합니다.
      if (_ambient == null) _loading = null;
    }
  }

  /// 효과음 파일을 미리 읽어 둡니다.
  @protected
  Future<void> preload() => FlameAudio.audioCache.loadAll(files);

  /// 재생기는 기본으로 재생 위치를 매 프레임 묻습니다. 쓰지 않는 값이라 꺼서 부담을 줄입니다.
  AudioPlayer _newPlayer() => AudioPlayer()
    ..audioCache = FlameAudio.audioCache
    ..positionUpdater = null;

  /// 강물 소리를 반복 재생으로 엽니다.
  @protected
  Future<Ambient> openAmbient(double volume) async {
    final p = _newPlayer();
    await p.setReleaseMode(ReleaseMode.loop);
    await p.play(AssetSource(river), volume: volume, ctx: _context);
    return _PlayerAmbient(p);
  }

  /// 음악 한 곡을 소리 없이 멈춘 상태로 엽니다.
  @protected
  Future<Ambient> openSong(String file) async {
    final p = _newPlayer();
    await p.setAudioContext(_context);
    await p.setReleaseMode(ReleaseMode.loop);
    await p.setVolume(0);
    await p.setSource(AssetSource(file));
    return _PlayerAmbient(p);
  }

  void play(String file, {double volume = 1}) {
    if (!_effects || !_started || _hidden) return;
    final p = _newPlayer();
    unawaited(p
        .play(AssetSource(file), volume: volume, ctx: _context, mode: PlayerMode.lowLatency)
        .catchError((_) {}));
    // 다 울린 재생기를 치웁니다(가장 긴 효과음이 2.5초).
    _effectPlayers[p] = Timer(const Duration(seconds: 5), () => _drop(p));
  }

  /// 울리고 있는 효과음 재생기와, 다 울린 뒤 치울 시각.
  final _effectPlayers = <AudioPlayer, Timer>{};

  void _drop(AudioPlayer p) {
    _effectPlayers.remove(p)?.cancel();
    unawaited(p.dispose().catchError((_) {}));
  }

  void setEffects(bool on) => _effects = on;

  void setMusic(bool on) {
    _music = on;
    _safe(_ambient?.setVolume(_volume));
    _syncMusic();
  }

  /// 스피커 버튼: 모두 끄거나, 끄기 전의 설정으로 되돌립니다.
  void setMuted(bool m) {
    if (m == muted) return;
    if (m) _before = (_music, _effects);
    final (a, b) = m ? (false, false) : _before;
    setEffects(b);
    setMusic(a);
  }

  void pauseAmbient() {
    _ambientOn = false;
    _syncAll();
  }

  void resumeAmbient() {
    _ambientOn = true;
    _syncAll();
  }

  /// 앱이 화면에서 사라지면 모두 멈추고, 돌아오면 이어서 냅니다.
  void setHidden(bool h) {
    if (h == _hidden) return;
    _hidden = h;
    _syncAll();
  }

  /// 앱이 다시 앞으로 왔을 때. 전화나 시리는 앱에 알리지 않고 소리를 끊을 수 있어, 나고 있어야 할 소리를 다시 냅니다.
  void wake() {
    if (_audible) {
      for (final t in _tracks) {
        if (t.playing) _resume(t);
      }
    }
    _syncAll();
  }

  /// 지금 구간. 바뀌면 두 곡이 겹쳐서 천천히 바뀝니다.
  void setScene(int i) {
    if (i == _scene) return;
    _scene = i;
    _syncMusic();
  }

  void dispose() {
    [..._effectPlayers.keys].forEach(_drop);
    _fader?.cancel();
    _disposed = true;
    for (final p in [_ambient, for (final t in _tracks) t.player]) {
      _safe(p?.dispose());
    }
    _ambient = null;
  }

  bool _disposed = false;

  /// 재생기가 거절해도(다른 앱이 소리를 쥐고 있을 때 등) 게임은 계속합니다.
  void _safe(Future<void>? f, {void Function()? failed}) {
    if (f != null) unawaited(f.then((_) {}, onError: (_) => failed?.call()));
  }

  /// 재생에 실패하면 멈춘 것으로 두어, 다음에 상태를 맞출 때 다시 시도합니다.
  void _resume(_Track t) {
    t.playing = true;
    _safe(t.player!.resume(), failed: () => t.playing = false);
  }

  void _syncAll() {
    _safe(_audible ? _ambient?.resume() : _ambient?.pause());
    _syncMusic();
  }

  /// 음악을 지금 상태(설정, 일시정지, 구간)에 맞춥니다.
  void _syncMusic() {
    if (_ambient == null) return;
    if (!_audible || !_music) {
      _fader?.cancel();
      _fader = null;
      for (final (i, t) in _tracks.indexed) {
        if (t.playing) _safe(t.player!.pause());
        t.playing = false;
        if (i != _scene) t.mix = 0;
      }
      return;
    }
    final t = _tracks[_scene];
    if (t.player == null) {
      _open(t, songs[_scene]);
    } else if (!t.playing) {
      if (t.mix == 0) {
        _safe(t.player!.setVolume(0));
        _safe(t.player!.rewind());
      }
      _resume(t);
    }
    if (_fading) _fader ??= Timer.periodic(_step, (_) => _fade());
  }

  double _target(_Track t) => identical(t, _tracks[_scene]) ? 1 : 0;
  bool get _fading => _tracks.any((t) => t.playing && t.mix != _target(t));

  void _fade() {
    final d = _step.inMilliseconds / 1000 / crossfade;
    for (final t in _tracks) {
      if (!t.playing || t.mix == _target(t)) continue;
      t.mix = (t.mix + (_target(t) > t.mix ? d : -d)).clamp(0, 1).toDouble();
      _safe(t.player!.setVolume(t.mix * _musicVolume));
      if (t.mix == 0) {
        _safe(t.player!.pause());
        t.playing = false;
      }
    }
    if (_fading) return;
    _fader?.cancel();
    _fader = null;
  }

  Future<void> _open(_Track t, String file) async {
    if (t.opening) return;
    t.opening = true;
    try {
      final p = await openSong(file);
      if (_disposed) return _safe(p.dispose());
      t.player = p;
      _syncMusic();
    } catch (_) {
      // 음악을 못 읽어도 강물 소리와 효과음은 그대로 납니다. 다음에 이 구간에 오면 다시 읽습니다.
    }
    t.opening = false;
  }
}
