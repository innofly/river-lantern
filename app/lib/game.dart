import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle, Shadow, TextAlign;

import 'art.dart';
import 'dock.dart';
import 'haptics.dart';
import 'letters.dart';
import 'items.dart';
import 'level.dart';
import 'paint.dart';
import 'rapids.dart';
import 'scene.dart';
import 'sound.dart';
import 'spin.dart';
import 'progress.dart';
import 'store.dart';
import 'theme.dart';
import 'tutorial.dart';

/// 게임 진행 상태.
enum Phase { menu, play, pause, crash, over }

/// 난이도별 수치.
class Diff {
  const Diff(this.id, this.name, {required this.s0, required this.acc, required this.max, required this.sp});

  final String id, name;

  /// 처음 속도, 초당 가속, 최고 속도(px/s).
  final double s0, acc, max;

  /// 패턴 사이 간격 배율. 클수록 여유롭습니다.
  final double sp;
}

const diffs = <String, Diff>{
  'easy': Diff('easy', '쉬움', s0: 140, acc: 4.5, max: 360, sp: 1.3),
  'normal': Diff('normal', '보통', s0: 170, acc: 7, max: 470, sp: 1),
  'hard': Diff('hard', '어려움', s0: 205, acc: 9.5, max: 560, sp: .8),
};

const maxLives = 3;

/// 강폭의 최대값(px). 폴드를 펼친 화면이나 태블릿에서 강이 너무 넓어져 게임이 쉬워지지 않도록,
/// 남는 폭은 강둑으로 채웁니다.
const maxRiver = 460.0;

/// 개발용 옵션. 출시(release) 빌드에서는 넣어도 듣지 않습니다.
/// 예: flutter build web --profile --dart-define=START_M=640 --dart-define=GOD=true
const debugStartMeters = kReleaseMode ? 0 : int.fromEnvironment('START_M');
const debugGod = !kReleaseMode && bool.fromEnvironment('GOD');

/// 다음 등불을 이 시간(초) 안에 모으면 연속이 이어집니다.
const chainWindow = 3.0;

/// 등불 5개 연속마다 배율 +1, 최대 ×5.
int multiplierFor(int chain) => math.min(5, 1 + chain ~/ 5);

/// 장애물과의 틈이 이 값(px)보다 좁으면 '아슬아슬' 보너스.
const grazeGap = 16.0;

const boatRadius = 12.0;
const whirlPull = 72.0, whirlCore = 22.0;

enum Kind { rock, log, pillar, whirl }

class Obstacle {
  Obstacle.rock(this.x, this.y, this.r, this.shape)
      : kind = Kind.rock,
        w = 0,
        h = 0,
        vx = 0;
  Obstacle.log(this.x, this.y, this.w, this.h, this.vx)
      : kind = Kind.log,
        r = 0,
        shape = const [];
  Obstacle.pillar(this.x, this.y, this.w, this.h)
      : kind = Kind.pillar,
        r = 0,
        vx = 0,
        shape = const [];
  Obstacle.whirl(this.x, this.y)
      : kind = Kind.whirl,
        r = whirlPull,
        w = 0,
        h = 0,
        vx = 0,
        shape = const [];

  Obstacle.copy(Obstacle o)
      : kind = o.kind,
        x = o.x,
        y = o.y,
        vx = o.vx,
        w = o.w,
        r = o.r,
        h = o.h,
        shape = o.shape;

  final Kind kind;
  double x, y, vx, w;
  final double r, h;
  final List<(double, double)> shape;
  bool gone = false;

  /// 한 번 배를 돌리고 놓아 준 소용돌이. 다시 끌어당기지 않고 흘러갑니다.
  bool used = false;

  /// 배를 놓아 준 뒤 사그라드는 정도. 1에서 0이 되면 사라집니다.
  double left = 1;

  /// 아슬아슬 판정: 배가 지나가는 동안 가장 가까웠던 틈(px)과 판정 여부.
  double clear = double.infinity;
  bool judged = false;

  bool get isRect => kind == Kind.log || kind == Kind.pillar;

  /// 그림 테마(ThemeId 순서). 나올 때의 구간 테마로 그려서, 구간이 바뀌어도 이미 떠 있는 물체 모양이 갑자기 바뀌지 않습니다.
  int look = 0;
}

class Deck {
  Deck(this.y, this.h);
  double y;
  final double h;

  /// 그림 테마([Obstacle.look] 참고).
  int look = 0;

  /// 세 번째 편지: 왼쪽 통로에 뜬 문양(lampMoon 또는 lampRabbit). 0이면 문양 없는 다리입니다. 오른쪽은 나머지 하나.
  int left = 0;

  /// 이 다리의 기둥에 배가 닿았는지. 닿으면 등이 걸리지 않습니다.
  bool touched = false;

  /// 다리를 지났는지(판정 끝).
  bool passed = false;

  /// 이 다리를 지나며 방금 건 그림과 그 뒤 지난 시간(초).
  int hung = 0;
  double hungT = 0;

  int get right => left == 0 ? 0 : lampMoon + lampRabbit - left;
}

class Lantern {
  Lantern(this.x, this.y, this.p) : base = x;
  double x, y, p, base;
  bool done = false;

  /// 그림 테마([Obstacle.look] 참고).
  int look = 0;

  /// 두 번째 편지의 방울. 0, 1, 2는 찾을 풍경 소리(음)의 순서이고, -1이면 방울 없는 등불입니다.
  int bell = -1;

  /// 급류의 등불인지. 급류에서 몇 개 모았는지 셀 때 씁니다.
  bool rapid = false;
}

/// 풍경 소리를 눈으로 보여 주는 물결 고리. 소리를 꺼도 몇 번째 음인지 크기로 알 수 있습니다.
class ChimeRing {
  ChimeRing(this.x, this.y, this.size, {this.delay = 0});
  double x, y, delay, t = 0;

  /// 고리가 퍼지는 최대 반지름(px).
  final double size;
  static const life = 1.1;
}

/// 강둑에 따로 놓는 그림 장식(버드나무, 연꽃, 한옥 등). 화면 아래로 나가면 위에서 그때 구간의 장식으로 다시 나옵니다.
class Prop {
  Prop(this.y, this.side);
  double y, phase = 0;

  /// -1 왼쪽 강둑, 1 오른쪽 강둑.
  final int side;

  /// 테마 순서와 그 테마의 장식 순서(theme.dart).
  int theme = 0, spec = 0;
}

class Ripple {
  Ripple(this.x, this.y, this.r, this.a);
  double x, y, r, a;
}

class Spark {
  Spark(this.x, this.y, this.vx, this.vy, this.life, this.color);
  double x, y, vx, vy, life;
  final Color color;
}

class Streak {
  Streak(this.x, this.y, this.l, this.a, this.s);
  double x, y;
  final double l, a, s;
}

/// 그림 파일이 없을 때 코드로 그리는 강둑 장식 하나(갈대, 연꽃 줄기, 축제 등불). 화면 아래로 나가면 위에서 새 구간 모양으로 다시 나옵니다.
class DecorItem {
  DecorItem(this.y, this.o, this.h, this.n, this.c, this.style);
  double y, o, h, c;
  int n;
  Decor style;
}

class Fly {
  Fly(this.x, this.y, this.p, this.v);
  double x, y, p;
  final double v;
}

/// 떠오르는 점수 글자.
/// 배에서 창문으로 날아가는 별빛.
class StarFlight {
  StarFlight(this.from, this.to);
  final Offset from;

  /// 내려앉을 곳. 집이 화면에서 흘러가므로 매 순간 다시 맞춥니다.
  Offset to;
  double t = 0;
  static const dur = .9;

  Offset get pos {
    final k = Curves.easeInOutCubic.transform((t / dur).clamp(0, 1).toDouble());
    // 위로 솟았다가 내려앉는 곡선.
    final mid = Offset((from.dx + to.dx) / 2, math.min(from.dy, to.dy) - 90);
    final a = Offset.lerp(from, mid, k)!, b = Offset.lerp(mid, to, k)!;
    return Offset.lerp(a, b, k)!;
  }
}

class Popup {
  Popup(this.x, this.y, this.tp);
  double x, y, life = 1;
  final TextPainter tp;
}

class RiverGame extends FlameGame {
  /// [seed]를 주면 패턴 순서가 늘 같습니다(테스트용).
  /// [art]가 없으면(테스트 등) 그림 파일 대신 코드로 그립니다. 게임 진행은 똑같습니다.
  /// [firstLesson]이면 화면 크기가 정해지는 대로 튜토리얼부터 시작합니다.
  RiverGame(this.store, this.sfx, {int? seed, this.art, bool firstLesson = false})
      : _rng = math.Random(seed),
        _itemRng = math.Random(seed == null ? null : seed + 7919),
        _scene = art == null ? null : Scene(art),
        _lessonWaiting = firstLesson {
    // 멈춘 화면은 update에서 쉬게 하고, 일시정지에서 벗어나면 다시 돌립니다.
    phase.addListener(() {
      if (phase.value != Phase.pause && paused) resumeEngine();
      // 창이 바뀌면 키를 뗀 것을 알 수 없으므로 누르던 방향키를 풉니다.
      if (phase.value != Phase.play) keyDir = 0;
    });
    diff = diffs[store.diff] ?? diffs['normal']!;
    best.value = store.best(diff.id);
    xp = effectiveXp(store.xp);
    level.value = levelForXp(xp);
    stars.value = math.min(store.letterStars, firstLetter.goal);
    bells.value = math.min(store.letterProgress(1), secondLetter.goal);
    bridge.value = math.min(store.letterProgress(2), thirdLetter.goal);
    lamps.value = store.lampArts;
    lamp.value = store.lamp;
    deco.value = store.deco;
    starsAtStart = stars.value;
    bellsAtStart = bells.value;
    bridgeAtStart = bridge.value;
    lampsAtStart = lamps.value;
    runLetter = activeLetter;
    lanterns = store.lanterns;
  }

  final Store store;
  final Sfx sfx;
  final Art? art;
  final Scene? _scene;
  /// 게임 진행용 난수(패턴 선택, 반전, 위치). 물결이나 불꽃 같은 꾸밈용 난수와 나눠 두어,
  /// 화면 크기나 갱신 빈도가 달라도 같은 [seed]면 같은 순서로 장애물이 나옵니다.
  final math.Random _rng;
  double _roll(double a, double b) => a + _rng.nextDouble() * (b - a);

  /// 꾸밈용 난수.
  final _fx = math.Random();

  /// 줍는 것과 급류 전용. 따로 두어 패턴이 나오는 순서에 영향을 주지 않습니다.
  final math.Random _itemRng;
  double _itemRoll((double, double) r) => r.$1 + (r.$2 - r.$1) * _itemRng.nextDouble();
  double rnd(double a, double b) => a + _fx.nextDouble() * (b - a);

  /// 판정은 이 간격(초)으로 나눠 계산합니다. 화면이 초당 20번이든 120번이든 같은 결과가 나오고,
  /// 한 번에 움직이는 거리가 작아(배 최대 약 18px) 바위를 건너뛰지 않습니다.
  static const step = 1 / 240;

  /// 한 프레임에 따라잡는 최대 시간(초). 이보다 오래 멈췄다가 돌아오면 넘는 시간은 버립니다.
  static const maxFrame = .1;

  /// 강둑에서 이 거리(px)보다 가까운 고정 통나무와 기둥은 강둑에 붙여 놓습니다.
  /// 화면 폭과 상관없이 강 끝으로 빠져나갈 수 있는지가 늘 같게 하려는 것입니다.
  static const edgeSnap = 50.0;

  /// 배가 강둑에 가장 붙을 수 있는 위치(배 중심과 강둑 사이 px).
  static const edgeReach = 22.0;

  double _acc = 0;

  // 화면에 보이는 값 (Flutter 위젯이 구독)
  final phase = ValueNotifier(Phase.menu);
  final score = ValueNotifier(0);
  final best = ValueNotifier(0);
  final lives = ValueNotifier(maxLives);

  /// 지금 구간의 화면 테마 순서(theme.dart). 상단 점수판이 이 값을 보고 테마를 바꿉니다.
  final look = ValueNotifier(0);

  /// 지금까지 모은 경험치와 레벨. 한 판이 끝날 때 점수만큼 오릅니다.
  int xp = 0;
  final level = ValueNotifier(1);

  /// 지금 레벨에서 쓰는 배(progress.dart의 boatTiers 순서).
  int get boatTier => tierForLevel(level.value);

  /// 마지막 판의 경험치 결과. 게임 오버 화면에서 씁니다.
  RunReward? reward;

  /// 지금까지 모은 등불 수(모든 판의 합). 그만둔 판도 넣고, 편지 연습과 튜토리얼은 뺍니다.
  int lanterns = 0;

  /// 폰에 적습니다. 등불마다 쓰지 않고 부딪힐 때, 멈출 때, 구간이 바뀔 때, 출발할 때 한꺼번에 씁니다.
  /// 앱이 뒤로 가면 자동으로 멈추므로, 플레이 중에 앱을 닫아도 남습니다.
  void _saveLanterns() {
    if (lanterns != store.lanterns) store.lanterns = lanterns;
  }

  // ---------- 출발 나루와 후일담(dock.dart) ----------

  int _lanternsAtStart = 0;

  /// 이번 판의 나루에 등불길이 있는지, 처음 켜지는 판인지(출발할 때 정합니다).
  bool dockLit = false, dockOpening = false;

  /// 처음 켜지는 판에서 켜진 등의 수.
  int _dockOn = 0;

  /// 이번 판에 등불길이 생길 만큼 모았는지. 결과 화면에서 씁니다.
  bool get dockJustGrown => _lanternsAtStart < dockLightsAt && lanterns >= dockLightsAt;

  /// 후일담이 와 있는지(아직 읽지 않음)와 읽었는지.
  bool get newsPending => store.news == newsArrived;
  bool get newsSeen => store.news >= newsRead;
  void readNews() {
    if (newsPending) store.news = newsRead;
  }

  /// 이번 판에 엄마와 아이의 밤배를 만나는지, 그 배의 가로 위치.
  /// 편지를 읽은 다음 판에는 꼭 만나고, 그 뒤로는 네 판에 한 번쯤 만납니다.
  bool nightBoat = false;
  double nightBoatX = 0;

  /// 뱃고동이 울리는 순간(별 창문 집이 배보다 150px 위에 왔을 때)의 거리(m).
  static const _hornMeters = houseMeters - 150 / 45;

  /// 밤배는 강물보다 1.5배 빠르게 내려오고, 뱃고동이 울릴 때 집 조금 위를 지납니다.
  double get _nightBoatY => boatY - 210 + (dist - _hornMeters) * 45 * 1.5;

  /// 밤배의 화면 위치. 이번 판에 만나지 않거나 화면 밖이면 null.
  Offset? nightBoatPos() {
    if (!nightBoat || W == 0) return null;
    final y = _nightBoatY;
    return y < -60 || y > H + 60 ? null : Offset(nightBoatX, y);
  }

  /// 밤배가 화면에 있는 동안 장애물과 등불이 겹치지 않게 비워 두는 구간(m).
  (double, double) get _calmWater {
    double at(double y) => _hornMeters + (y - boatY + 210) / 67.5; // 밤배가 화면 y에 오는 거리
    // 앞뒤로 2m(90px)씩 더 비웁니다.
    return (at(H + 60) - (H + 60 - boatY) / 45 - 2, at(-60) + (boatY + 60) / 45 + 2);
  }

  /// 지금 패턴을 내보내면 밤배와 겹치는지. 겹치면 지나간 뒤로 미룹니다.
  bool _waitForNightBoat() {
    if (!nightBoat) return false;
    final (from, to) = _calmWater;
    final m = dist + (boatY + 40) / 45;
    if (m >= to || m + 250 / 45 <= from) return false;
    untilNext = (to - m) * 45;
    return true;
  }

  void _stepDock(double dt) {
    if (phase.value != Phase.play) return;
    if (dockOpening && _dockOn < dockPosts && dist >= dockPostMeters(_dockOn) - dockLightAhead) {
      // 한 번에 하나씩, 음이 올라가며 켜집니다.
      if (t > (_dockOn == 0 ? .35 : _dockLitAt[_dockOn - 1] + .17)) {
        sfx.play('coin${_dockOn % 8}.wav', volume: .45);
        _dockLitAt[_dockOn] = t;
        _dockOn++;
      }
    }
    if (nightBoat) {
      if (store.news == newsRead && dist > _hornMeters) store.news = newsMet;
      // 플레이어의 배가 가까이 오면 반대쪽으로 비켜 갑니다. 닿아도 아무 일이 없습니다.
      final to = laneX(boatX < W * .54 ? .8 : .2);
      nightBoatX += (to - nightBoatX).clamp(-150 * dt, 150 * dt).toDouble();
    }
  }

  /// 등마다 켜진 때(초).
  final _dockLitAt = List.filled(dockPosts, 0.0);

  /// [i]번째 등의 밝기(0~1).
  double dockGlow(int i) {
    if (!dockLit) return 0;
    if (!dockOpening) return 1;
    return i < _dockOn ? math.min(1, (t - _dockLitAt[i]) / .5) : 0;
  }

  /// 출발 나루: 나무 나루터와 강둑을 따라 선 등대. 보통 판에서만 그립니다.
  void drawDock(Canvas c) {
    final p = phase.value;
    if (lesson != null || practice != null || p == Phase.menu || p == Phase.over) return;
    double y(double m) => boatY - (m - dist) * 45;
    if (y(dockPostMeters(dockPosts - 1)) - 60 > H) return;
    final jy = y(-.4);
    if (jy < H + 40) drawJetty(c, bank, jy);
    final img = _scene?.art.of(themes[ThemeId.moonlight.index], 'lantern');
    for (var i = dockPosts - 1; i >= 0; i--) {
      final py = y(dockPostMeters(i));
      if (py < -10 || py > H + 60) continue;
      final left = i.isEven;
      drawDockPost(c, left ? bank - 7 : W - bank + 7, py, left ? 1 : -1, dockGlow(i), t, lantern: img);
    }
  }

  void drawNightBoatIn(Canvas c) {
    final p = nightBoatPos();
    if (p != null && phase.value != Phase.menu && phase.value != Phase.over) {
      drawNightBoat(c, p.dx, p.dy, t, horn: houseBlink);
    }
  }

  // ---------- 튜토리얼(tutorial.dart) ----------

  /// 배우는 중이거나 막 마쳤으면(phase가 over) 그 진행 상태. 보통 판이면 null.
  Lesson? lesson;

  /// 앱을 처음 켜서 튜토리얼이 곧 시작되는지. 이때는 메뉴를 보여 주지 않습니다.
  bool get lessonWaiting => _lessonWaiting;
  bool _lessonWaiting;

  void startLesson() => start(asLesson: true);

  /// 튜토리얼에서 단계를 해냈을 때의 칭찬.
  void cheer(String text) {
    _popup(W / 2, boatY - 90, text, const Color(0xFFFFE6A0), size: 26);
    sfx.play('combo.wav');
    Haptics.light();
  }

  void _stepLesson(Lesson l, double dt, double v) {
    l.tick(this, dt, v);
    if (!l.finished) return;
    store.tutorialDone = true;
    _clearRiver();
    score.value = 0;
    chain = 0;
    chainT = 0;
    phase.value = Phase.over;
  }

  // ---------- 편지(letters.dart) ----------

  /// 첫 편지를 위해 모은 등불 수. 판이 끝나도 남습니다.
  final stars = ValueNotifier(0);

  /// 배에 단 장식(letters.dart의 decoStar 등). 빈 문자열이면 없음.
  final deco = ValueNotifier('');

  /// 이번 판을 시작할 때의 편지 진행도.
  int starsAtStart = 0;

  /// 두 번째 편지를 위해 찾은 풍경 소리 수(방울 등불). 판이 끝나도 남습니다.
  final bells = ValueNotifier(0);
  int bellsAtStart = 0;

  /// 세 번째 편지를 채웠는지(다리에 등을 걸면 1).
  final bridge = ValueNotifier(0);
  int bridgeAtStart = 0;

  /// 모은 다리 그림(비트 합)과 지금 다리에 걸어 둔 그림(0이면 아직 빈자리).
  final lamps = ValueNotifier(0);
  int lampsAtStart = 0;
  final lamp = ValueNotifier(0);
  static const allLamps = lampMoon | lampRabbit;

  /// 세 번째 편지는 끝냈지만 반대쪽 그림이 아직 남았는지.
  bool get lampLeft => isDone(2) && replySeen(2) && lamps.value != allLamps;

  /// 이번 판이 남은 그림을 모으는 판인지(시작할 때 기준).
  bool runLamps = false;

  /// 이번 판을 시작할 때 채우던 편지(letters 안 순서). 없으면 null. 화면 위 진행 표시와 결과 화면에 씁니다.
  int? runLetter;

  ValueNotifier<int> progressOf(int i) => [stars, bells, bridge][i];
  int _atStart(int i) => [starsAtStart, bellsAtStart, bridgeAtStart][i];
  bool isDone(int i) => progressOf(i).value >= letters[i].goal;
  bool replySeen(int i) => store.letterReplySeen(i);

  /// 편지 [i]가 와 있는지. 첫 편지는 처음부터, 다음 편지는 앞 편지의 답장을 읽으면 옵니다.
  bool isOpen(int i) => i == 0 || replySeen(i - 1);

  /// 이번 판에 편지 [i]를 완성했는지.
  bool justDone(int i) => _atStart(i) < letters[i].goal && isDone(i);

  /// 지금 채우는 편지. 모두 완성했거나, 완성하고 답장을 기다리는 중이면 null.
  int? get activeLetter {
    for (var i = 0; i < letters.length; i++) {
      if (!isOpen(i) || (isDone(i) && !replySeen(i))) return null;
      if (!isDone(i)) return i;
    }
    return null;
  }

  /// 완성했지만 답장을 아직 읽지 않은 편지. 다음 출발 때 그 답장을 보여 줍니다.
  int? get pendingReply {
    for (var i = 0; i < letters.length; i++) {
      if (isDone(i) && !replySeen(i)) return i;
    }
    return null;
  }

  bool get letterDone => isDone(0);

  /// 이번 판에 첫 편지를 완성했는지.
  bool get letterJustDone => justDone(0);

  /// 편지를 완성했고 답장을 아직 읽지 않았는지. 다음 출발 때 답장을 보여 줍니다.
  bool get replyPending => pendingReply != null;

  /// 기다리던 답장을 읽었습니다. 그 편지의 장식을 받고 바로 답니다. 다음 편지가 있으면 이제 옵니다.
  void readReply() {
    final i = pendingReply;
    if (i == null) return;
    store.setLetterReplySeen(i, true);
    if (letters[i].deco.isNotEmpty) setDeco(letters[i].deco);
  }

  /// 받은 장식 목록(답장을 읽은 편지의 장식, 그림을 다 모으면 달토끼배).
  List<String> get decoChoices => [
        for (var i = 0; i < letters.length; i++)
          if (letters[i].deco.isNotEmpty && replySeen(i)) letters[i].deco,
        if (lamps.value == allLamps) decoRabbit,
      ];

  /// 장식을 바꿉니다. 빈 문자열이면 뗍니다. 아직 받지 않은 장식은 달 수 없습니다.
  void setDeco(String v) {
    if (v.isNotEmpty && !decoChoices.contains(v)) return;
    deco.value = v;
    store.deco = v;
  }

  /// 다리에 걸 그림을 바꿉니다. 모은 그림만 걸 수 있습니다.
  void setLamp(int v) {
    if (v == 0 || lamps.value & v == 0) return;
    lamp.value = v;
    store.lamp = v;
  }

  // ---------- 편지 연습 ----------

  /// 연습 중인 편지(letters 안 순서). 보통 판이면 null.
  /// 연습은 편지의 구간에서 바로 시작해 [practiceMeters]만 가고, 편지 진행만 남깁니다(최고 기록·경험치 제외).
  int? practice;

  /// 연습에서 편지를 채운 뒤 결과 화면까지 남은 시간(초). 음수면 아직.
  double _practiceEnd = -1;

  /// 연습할 편지가 속한 구간에 닿아 본 적이 있는지. 이 기능이 생기기 전에 방울을 모은 사람도 인정합니다.
  bool hasReached(int section) => math.max(store.reached, bells.value > 0 ? 1 : 0) >= section;

  /// 지금 연습할 수 있거나, 구간에 닿으면 연습할 수 있는 편지. 첫 편지는 출발하자마자 채울 수 있어 연습이 없습니다.
  int? get _practiceTarget {
    if (pendingReply != null) return null;
    final i = activeLetter ?? (lampLeft ? 2 : null);
    return i == null || i == 0 ? null : i;
  }

  /// 지금 연습할 수 있는 편지. 없으면 null.
  int? get practiceLetter {
    final i = _practiceTarget;
    return i != null && hasReached(i) ? i : null;
  }

  /// 연습이 아직 잠긴 편지(그 구간에 닿은 적 없음). 없으면 null.
  int? get lockedPractice {
    final i = _practiceTarget;
    return i != null && !hasReached(i) ? i : null;
  }

  void startPractice() {
    final i = practiceLetter;
    if (i != null) start(practiceOf: i);
  }

  void _markReached() {
    if (practice != null) return;
    final s = math.min(secIdx, sections.length - 1);
    if (s > store.reached) store.reached = s;
  }

  /// 연습에서 이번 판의 할 일(편지 또는 남은 그림)을 해냈는지.
  bool get practiceDone => practice != null && (justDone(practice!) || lamps.value != lampsAtStart);

  void _stepPractice(double dt) {
    final i = practice;
    if (i == null) return;
    if (_practiceEnd < 0 && practiceDone) {
      // 등이 걸리거나 풍경이 울리는 모습을 보고 끝나도록 잠깐 더 흘러갑니다. 새 장애물은 나오지 않습니다.
      _practiceEnd = 1.8;
      untilNext = 1e9;
    }
    if (_practiceEnd >= 0) {
      inv = math.max(inv, .1);
      _practiceEnd = math.max(0, _practiceEnd - dt);
    }
    if (_practiceEnd == 0 || dist - sectionStartMeters(i) >= practiceMeters) _gameOver();
  }

  // ---------- 세 번째 편지: 돌다리의 달과 토끼 ----------

  double _lastBridgeAt = -1e9;

  /// 한 판에 그림 하나만 걸 수 있습니다. 아직 걸지 않았고 모을 그림이 남았는지.
  bool get _lampNeeded => (activeLetter == 2 || lampLeft) && lamps.value == lampsAtStart;

  /// 문양이 뜬 다리를 내보내는 구간인지. 이미 떠 있는 다리는 다음 구간으로 넘어가도 등을 걸 수 있습니다.
  bool get _seekLamp => _lampNeeded && section.theme == ThemeId.festival;

  /// 지금 돌다리를 내보낼 때인지. 축제에 들어서면 먼저 안내 글이 나오고, 조금 뒤 첫 다리가 나옵니다.
  bool get _wantBridge =>
      _seekLamp &&
      dist - sectionStartMeters(secIdx) >= bridgeMeters &&
      dist - _lastBridgeAt >= bridgeGapMeters &&
      !decks.any((d) => d.left != 0 && !d.passed);

  /// 다리 통로의 가운데(왼쪽, 오른쪽). 패턴 '돌다리'의 등불 자리와 같습니다.
  double get gateLeft => laneX(.29);
  double get gateRight => laneX(.71);

  /// 통로에 뜬 문양의 세로 위치. 다리와 등불보다 아래(배가 먼저 만나는 쪽)입니다.
  double gateY(Deck d) => d.y + d.h + 46;

  void _stepBridge(double dt) {
    for (final d in decks) {
      if (d.hung != 0) d.hungT += dt;
      if (d.left == 0 || d.passed) continue;
      // 배가 다리를 완전히 벗어나면 판정합니다. 가운데 기둥의 어느 쪽으로 지났는지가 고른 그림입니다.
      if (d.y <= boatY + boatRadius) continue;
      d.passed = true;
      if (!_lampNeeded || phase.value != Phase.play) continue;
      final art = boatX < W / 2 ? d.left : d.right;
      if (d.touched) {
        _popup(W / 2, boatY - 90, '기둥에 닿았어요. 다음 다리에서 다시!', const Color(0xFFBFE6FF), size: 18);
      } else if (lamps.value & art != 0) {
        _popup(W / 2, boatY - 90, '${lampNames[art]} 등은 이미 있어요', const Color(0xFFBFE6FF), size: 18);
      } else {
        _hangLamp(d, art);
      }
    }
  }

  /// 고른 등을 다리의 빈자리에 겁니다. 바로 저장합니다.
  void _hangLamp(Deck d, int art) {
    d.hung = art;
    lamps.value |= art;
    store.lampArts = lamps.value;
    setLamp(art);
    if (!isDone(2)) {
      bridge.value = thirdLetter.goal;
      store.setLetterProgress(2, bridge.value);
      _popup(W / 2, boatY - 90, '다리에 ${lampNames[art]} 등이 걸렸어요', const Color(0xFFFFE6A0), size: 22);
    } else {
      setDeco(decoRabbit);
      _popup(W / 2, boatY - 90, '달토끼배가 되었어요', const Color(0xFFFFE6A0), size: 22);
    }
    sfx.play('lamp.wav');
    Haptics.light();
    for (var i = 0; i < 18; i++) {
      final a = rnd(0, math.pi * 2), s = rnd(40, 150);
      sparks.add(Spark(W / 2, d.y + d.h, math.cos(a) * s, math.sin(a) * s - 40, 1, const Color(0xFFFFD27A)));
    }
  }

  /// 두 통로의 물 위에 뜬 달과 토끼 문양. 배보다 먼저(아래에) 그립니다. 화면 위에서 갑자기 나타나지 않게 서서히 밝아집니다.
  void drawGates(Canvas c) {
    for (final d in decks) {
      if (d.left == 0) continue;
      // 지나간 뒤에는 서서히 사라집니다.
      final y = gateY(d);
      final fade = d.passed || !_lampNeeded
          ? 0.0
          : math.min(1 - (y - boatY - 10) / 60, (y - 10) / 50).clamp(0, 1).toDouble();
      if (fade <= 0) continue;
      for (final (x, art) in [(gateLeft, d.left), (gateRight, d.right)]) {
        // 이미 모은 그림은 흐리게 보입니다.
        final a = fade * (lamps.value & art != 0 ? .35 : 1);
        drawLampMark(c, x, y + math.sin(t * 2 + art) * 1.5, 19, art, a, pulse: (t * .8 + art * .5) % 1);
      }
    }
  }

  /// 다리 아래 가운데에 거는 등. 세 번째 편지가 온 뒤부터 빈 고리가 보이고, 등을 고르면 그 등이 걸립니다.
  /// [hook]은 고리의 화면 위치입니다.
  void drawBridgeLamp(Canvas c, Deck d, Offset hook) {
    if (!isOpen(2)) return;
    // 이번에 그림을 고르는 다리는, 지나가며 등이 걸리는 순간까지 비어 있습니다.
    final art = d.hung != 0 ? d.hung : (d.left != 0 && !d.passed && !isDone(2) ? 0 : lamp.value);
    final pop = d.hung != 0 ? Curves.easeOutBack.transform((d.hungT / .4).clamp(0, 1).toDouble()) : 1.0;
    final swing = math.sin(t * 1.5) * .06 + (d.hung != 0 ? .3 * math.exp(-d.hungT * 2) * math.sin(d.hungT * 9) : 0);
    drawHangingLamp(c, hook.dx, hook.dy, art, swing.toDouble(), scale: pop);
  }

  /// 이번 판을 시작할 때 채우던 편지(
  /// 연꽃 못 어귀 풍경이 울리기 시작한 뒤 지난 시간(초). 음수면 조용함.
  double chimeRing = -1;
  int _chimeRungIdx = -1;
  double _lastBellAt = -1e9;
  List<ChimeRing> chimeRings = [];

  /// 뱃머리 방울(풍경 달린 배 장식)의 흔들림 각도(라디안, 화면 기준)와 각속도.
  double bellAng = 0, bellVel = 0;
  double _prevVx = 0;

  /// 연꽃 못 어귀 풍경을 매단 처마 끝(고리)의 화면 위치와 그 구간 번호. 화면 밖이면 null.
  /// 판이 끝난 뒤에도 강은 흐릅니다. 그동안 흐른 거리(px)만큼 강가의 집과 풍경도 함께 내려갑니다.
  double _drift = 0;

  (Offset, int)? _chime() {
    if (W == 0) return null;
    for (final idx in [secIdx - 1, secIdx, secIdx + 1]) {
      if (idx < 0 || idx % sections.length != 1) continue;
      final y = boatY - (sectionStartMeters(idx) + chimeMeters - dist) * 45 + _drift;
      if (y > -140 && y < H + 80) return (Offset(W - math.max(bank, 30) - 18, y), idx);
    }
    return null;
  }

  Offset? chimePos() => _chime()?.$1;

  /// 방울 등불을 내보낼 때인지: 두 번째 편지를 채우는 중이고, 연꽃 못 구간이고, 화면에 방울 등불이 없을 때.
  bool _wantBell() =>
      activeLetter == 1 &&
      section.theme == ThemeId.hanji &&
      dist - _lastBellAt >= bellGapMeters &&
      !lans.any((l) => l.bell >= 0);

  /// 창문 불빛(0~1). 편지를 완성하면 별이 날아가 닿은 뒤 켜집니다.
  double houseLight = 0;

  /// 지난 판에 켠 창문이 배를 알아보고 깜박이기 시작한 뒤 지난 시간(초). 음수면 아직.
  double houseBlink = -1;

  /// 별이 창문에 닿은 순간 번지는 빛(1 → 0).
  double houseFlash = 0;

  /// 창문으로 날아가는 별빛. 없으면 null.
  StarFlight? starFly;

  /// 별 창문 집의 화면 위치(창문 중심). 화면 밖이거나 첫 구간이 아니면 null.
  Offset? housePos() {
    if (dist > 300 || W == 0) return null;
    final y = boatY - (houseMeters - dist) * 45 + _drift;
    if (y < -90 || y > H + 90) return null;
    return Offset(math.max(bank, 34), y);
  }

  late Diff diff;
  String cause = 'rock';
  bool newBest = false;

  // 이번 판 기록
  int got = 0, chain = 0, maxChain = 0, grazes = 0, bonus = 0;
  double chainT = 0;
  int get mult => multiplierFor(chain);

  double W = 0, H = 0, bank = 30;
  double boatX = 0, boatTx = 0, boatY = 0, tilt = 0;
  double t = 0, speed = 90, dist = 0, untilNext = 0, ripT = 0, flow = 0;
  double crashT = 0, shake = 0, inv = 0, flash = 0;
  int keyDir = 0;

  /// 기기의 '동작 줄이기'가 켜져 있으면 화면을 흔들지 않고, 부딪힐 때의 붉은 번쩍임을 줄입니다.
  bool reduceMotion = false;

  /// 소용돌이에 빨려 들어 돌고 있거나 튕겨 나가는 중이면 그 움직임.
  Spin? spin;
  Obstacle? _spinIn;
  bool get airborne => spin?.tossing ?? false;

  /// 강물의 빠르기 배율. 배가 도는 동안 거의 멈췄다가, 튕겨 나온 뒤 천천히 돌아옵니다.
  double _calm = 1;
  static const _calmBack = 1.8;

  /// 튕겨 나올 때 손가락이 있던 자리. 그 근처에서 조금 떨리는 것만으로는 배가 끌려가지 않습니다.
  double? _heldX, _fingerX;
  String? lastPattern;

  // 구간
  int secIdx = 0;
  Section get section => sections[secIdx % sections.length];
  int get tier => math.min(secIdx, 2);
  Section _fromSection = sections[0];
  Section get fromSection => _fromSection;
  RiverTheme get theme => themes[section.theme.index];
  RiverTheme get fromTheme => themes[_fromSection.theme.index];
  double secK = 1, bannerT = 0;
  TextPainter? _banner;
  double _bannerDur = 2.6;

  List<Obstacle> obs = [];
  List<Deck> decks = [];
  List<Lantern> lans = [];
  List<Ripple> rips = [];
  List<Spark> sparks = [];
  List<Streak> streaks = [];
  List<DecorItem> decorL = [], decorR = [];
  List<Fly> flies = [];
  List<Prop> props = [];
  /// 지금 화면에 있는 급류(rapids.dart)와, 물살이 배를 미는 정도(0~1).
  Rapids? rapids;
  double rush = 0;
  double _nextRapids = 0;
  List<Pickup> pickups = [];
  List<SkipStone> stones = [];

  /// 연잎이 배를 감싸고 있는지. 한 번 막으면 사라집니다.
  bool leaf = false;

  /// 연잎을 두른 뒤 지난 시간(초). 펼쳐지는 모습에 씁니다.
  double leafT = 0;
  double _nextPickup = 0;
  List<Popup> popups = [];
  Paint? _water;
  double _waterK = -1;

  @override
  Color backgroundColor() => const Color(0xFF0B2638);

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _layout(size.x, size.y);
  }

  void _layout(double w, double h) {
    if (w <= 0 || h <= 0) return;
    final oldW = W, oldBank = bank, oldBoatY = boatY;
    final resized = oldW > 0 && (oldW != w || H != h);
    W = w;
    H = h;
    bank = math.max((W * .07).clamp(18, 54).toDouble(), (W - maxRiver) / 2);
    boatY = H * .74;
    if (resized) _remap(oldW, oldBank, oldBoatY);
    _waterK = -1;
    streaks = [
      for (var i = 0; i < (W * H / 9000).round(); i++)
        Streak(rnd(bank, W - bank), rnd(0, H), rnd(14, 46), rnd(.05, .16), rnd(.8, 1.25))
    ];
    decorL = _fillDecor();
    decorR = _fillDecor();
    props = [for (final side in const [-1, 1]) ..._fillProps(side)];
    flies = [
      for (var i = 0; i < 9; i++)
        Fly(_fx.nextBool() ? rnd(0, bank + 20) : rnd(W - bank - 20, W), rnd(0, H), rnd(0, 6), rnd(.3, .9))
    ];
    if (boatX == 0) boatX = boatTx = W / 2;
    boatX = boatX.clamp(bank + edgeReach, W - bank - edgeReach).toDouble();
    boatTx = boatTx.clamp(bank + edgeReach, W - bank - edgeReach).toDouble();
  }

  /// 화면 크기가 바뀌면(폴드를 접거나 펼칠 때, 태블릿 분할 화면) 강 위의 물체를 새 강폭에 옮깁니다.
  /// 강폭 안의 상대 위치와 배까지 남은 거리는 그대로 둡니다. 강둑에 붙은 물체는 계속 붙어 있습니다.
  void _remap(double oldW, double oldBank, double oldBoatY) {
    final oldRw = oldW - 2 * oldBank, rw = W - 2 * bank;
    final k = rw / oldRw;
    double lane(double x) => laneX((x - oldBank - laneMargin) / (oldRw - 2 * laneMargin));
    final dy = boatY - oldBoatY;
    // 화면이 낮아지면 떠 있던 것들이 위로 당겨집니다. 다음 패턴도 그만큼 늦춰 간격을 지킵니다.
    if (dy < 0) untilNext -= dy;
    for (final o in obs) {
      o.y += dy;
      if (o.isRect) {
        final atLeft = o.x <= oldBank + .5, atRight = o.x + o.w >= oldW - oldBank - .5;
        final cx = lane(o.x + o.w / 2);
        if (o.kind == Kind.log) {
          o.w *= k;
          o.vx *= k;
        }
        o.x = atLeft
            ? bank
            : atRight
                ? W - bank - o.w
                : (cx - o.w / 2).clamp(bank, W - bank - o.w).toDouble();
      } else {
        o.x = lane(o.x);
      }
    }
    for (final d in decks) {
      d.y += dy;
    }
    for (final l in lans) {
      l.y += dy;
      l.base = lane(l.base);
      l.x = lane(l.x);
    }
    rapids?.y += dy;
    for (final k in pickups) {
      k.y += dy;
      k.x = lane(k.x);
    }
    for (final s in stones) {
      s.y += dy;
      s.x = lane(s.x);
    }
    for (final p in popups) {
      p.y += dy;
      p.x = lane(p.x);
    }
    rips = [];
    sparks = [];
    boatX = lane(boatX);
    boatTx = lane(boatTx);
    if (spin case final s? when s.tossing) {
      s.fromX = lane(s.fromX);
      s.toX = lane(s.toX);
      s.fromY += dy;
    }
  }

  /// 강둑 장식을 한쪽에 깔고, 그 줄이 한 바퀴 도는 길이를 정합니다.
  /// 화면 아래로 빠진 장식은 정확히 한 바퀴 길이만큼 위로 올라가므로, 장식 사이 간격(120~240px)이 계속 유지됩니다.
  /// (빠질 때마다 새 간격을 뽑으면 간격의 합이 조금씩 줄거나 늘어, 오래 가면 화면 위쪽에 빈틈이 생깁니다.)
  List<Prop> _fillProps(int side) {
    final a = <Prop>[];
    final y0 = H + 120 - rnd(0, 120);
    var y = y0;
    for (; y > -460; y -= rnd(120, 240)) {
      a.add(_rollProp(Prop(y, side)));
    }
    _propCycle[side < 0 ? 0 : 1] = y0 - y;
    return a;
  }

  final _propCycle = [0.0, 0.0];

  Prop _rollProp(Prop p) {
    final th = section.theme.index;
    final specs = themes[th].props;
    var roll = _fx.nextInt(specs.fold(0, (s, e) => s + e.weight));
    var i = 0;
    while (roll >= specs[i].weight) {
      roll -= specs[i].weight;
      i++;
    }
    return p
      ..theme = th
      ..spec = i
      ..phase = rnd(0, 6);
  }

  List<DecorItem> _fillDecor() {
    final a = <DecorItem>[];
    for (var y = -60.0; y < H + 60; y += rnd(16, 30)) {
      a.add(_rerollDecor(DecorItem(y, 0, 0, 0, 0, section.decor)));
    }
    return a;
  }

  DecorItem _rerollDecor(DecorItem d) {
    d
      ..o = rnd(-6, 14)
      ..h = rnd(14, 30)
      ..n = 2 + _fx.nextInt(3)
      ..c = _fx.nextDouble()
      ..style = section.decor;
    return d;
  }

  // ---------- 조작 ----------

  void aim(double x, {bool down = false}) {
    if (phase.value != Phase.play || W == 0) return;
    _fingerX = x;
    if (spin != null) return;
    if (_heldX case final h?) {
      if (!down && (x - h).abs() < 12) return;
      _heldX = null;
    }
    boatTx = x.clamp(bank + edgeReach, W - bank - edgeReach).toDouble();
  }

  void setDiff(String id) {
    final d = diffs[id];
    if (d == null) return;
    diff = d;
    store.diff = id;
    best.value = store.best(id);
  }

  /// 출발합니다. [practiceOf]를 주면 그 편지의 구간에서 시작하는 연습입니다([startPractice]).
  /// [asLesson]이면 튜토리얼입니다([startLesson]).
  void start({int? practiceOf, bool asLesson = false}) {
    _saveLanterns();
    practice = practiceOf;
    lesson = asLesson ? Lesson() : null;
    _lessonWaiting = false;
    _practiceEnd = -1;
    _lastBridgeAt = -1e9;
    _clearRiver();
    rips = [];
    sparks = [];
    t = 0;
    speed = diff.s0;
    dist = 0;
    got = chain = maxChain = grazes = bonus = 0;
    chainT = _drift = 0;
    _graceAt = -1e9;
    untilNext = 200;
    crashT = shake = inv = flash = 0;
    lastPattern = null;
    newBest = false;
    reward = null;
    starsAtStart = stars.value;
    bellsAtStart = bells.value;
    bridgeAtStart = bridge.value;
    lampsAtStart = lamps.value;
    runLetter = asLesson ? null : activeLetter;
    runLamps = !asLesson && lampLeft;
    chimeRing = -1;
    _chimeRungIdx = -1;
    _lastBellAt = -1e9;
    chimeRings = [];
    bellAng = bellVel = _prevVx = 0;
    houseLight = letterDone ? 1 : 0;
    houseBlink = -1;
    houseFlash = 0;
    starFly = null;
    score.value = 0;
    lives.value = maxLives;
    boatX = boatTx = W / 2;
    tilt = 0;
    dist = asLesson
        ? 0
        : practiceOf == null
            ? debugStartMeters.toDouble()
            : sectionStartMeters(practiceOf);
    _nextPickup = dist + pickupFirst;
    _nextRapids = dist + _itemRoll(rapidsFirst);
    _enterSection(sectionIndexAt(dist), announce: false);
    if (practiceOf != null) _showBanner();
    final sail = practiceOf == null && !asLesson;
    _lanternsAtStart = lanterns;
    dockLit = sail && lanterns >= dockLightsAt;
    dockOpening = dockLit && store.dock < 1;
    _dockOn = 0;
    if (dockOpening) {
      store.dock = 1;
      _showBanner(title: '나루의 등불길', note: '모아 온 등불이 강가를 밝혀요');
    }
    nightBoat = sail && newsSeen && dist < _hornMeters - 12 && (store.news == newsRead || _fx.nextInt(4) == 0);
    nightBoatX = laneX(.5);
    _acc = 0;
    phase.value = Phase.play;
    sfx.resumeAmbient();
    sfx.play('start.wav');
  }

  void pause() {
    if (phase.value != Phase.play) return;
    _saveLanterns();
    // 부딪힌 직후 멈춰도 멈춘 화면이 흔들리거나 붉게 남지 않습니다.
    shake = flash = 0;
    phase.value = Phase.pause;
    sfx.pauseAmbient();
  }

  /// 계속하기 직후의 보호 시간(초)과, 다시 받을 수 있을 때까지의 간격(초).
  static const _grace = 1.2, _graceGap = 10.0;
  double _graceAt = -1e9;

  void resume() {
    if (phase.value != Phase.pause) return;
    // 손가락이 버튼에서 배로 돌아올 틈을 줍니다. 거듭 멈춰서 계속 받을 수는 없습니다.
    if (t - _graceAt >= _graceGap) {
      _graceAt = t;
      inv = math.max(inv, _grace);
    }
    phase.value = Phase.play;
    sfx.resumeAmbient();
  }

  void skipLesson() {
    if (lesson == null) return;
    pause();
    toMenu();
  }

  /// 메뉴로 갑니다. 일시정지 중에 그만두면 그 판은 기록하지 않고 강을 비웁니다.
  void toMenu() {
    if (phase.value == Phase.pause) {
      _clearRiver();
      score.value = 0;
      chain = 0;
      chainT = inv = flash = shake = bannerT = 0;
    }
    // 튜토리얼 중에 메뉴로 가면 건너뛴 것으로 봅니다.
    if (lesson != null) store.tutorialDone = true;
    lesson = null;
    practice = null;
    phase.value = Phase.menu;
    sfx.resumeAmbient();
  }

  void _clearPopups() {
    for (final p in popups) {
      p.tp.dispose();
    }
    popups = [];
  }

  void _clearRiver() {
    spin = _spinIn = null;
    _heldX = _fingerX = null;
    _calm = 1;
    pickups = [];
    stones = [];
    leaf = false;
    rapids = null;
    rush = 0;
    obs = [];
    decks = [];
    lans = [];
    _clearPopups();
  }

  // ---------- 구간 ----------

  void _enterSection(int idx, {bool announce = true}) {
    _fromSection = announce ? section : sections[idx % sections.length];
    secIdx = idx;
    look.value = section.theme.index;
    sfx.setScene(section.theme.index);
    _markReached();
    secK = announce ? 0 : 1;
    _waterK = -1;
    if (!announce) {
      bannerT = 0;
      for (final d in [...decorL, ...decorR]) {
        d.style = section.decor;
      }
      for (final p in props) {
        _rollProp(p);
      }
      return;
    }
    _saveLanterns();
    _showBanner();
    sfx.play('section.wav');
  }

  /// 구간 이름 아래에 함께 보여 줄 편지 안내. 그 구간에서 할 일이 있을 때만 나옵니다.
  String? get _bannerHint {
    if (activeLetter == 1 && section.theme == ThemeId.hanji) return '방울 달린 등불을 찾아보세요';
    if (!_seekLamp) return null;
    final one = lampNames[allLamps - lamps.value];
    return one == null ? '다리에서 달과 토끼 중 골라 지나가세요' : '다리에서 $one 쪽으로 지나가 보세요';
  }

  void _showBanner({String? title, String? note}) {
    final hint = title == null ? _bannerHint : note;
    bannerT = _bannerDur = hint == null ? 2.6 : 3.4;
    _banner?.dispose();
    _banner = TextPainter(
      text: TextSpan(
        text: title ?? section.name,
        style: const TextStyle(
          fontFamily: 'Jua',
          fontSize: 30,
          color: Color(0xFFFFE2A8),
          shadows: [Shadow(color: Color(0xCC000000), blurRadius: 8)],
        ),
        children: [
          if (hint != null)
            TextSpan(text: '\n$hint', style: const TextStyle(fontSize: 16, height: 1.5, color: Color(0xFFF4EAD8))),
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.max(120, W - 60));
  }

  // ---------- 패턴 생성 ----------

  /// 강폭 안 가로 위치(0~1)를 화면 x 좌표로 바꿉니다.
  double laneX(double f) => bank + laneMargin + f * (W - 2 * bank - 2 * laneMargin);
  static const laneMargin = 24.0;

  Pattern _pickPattern() {
    // 첫 편지를 채우는 중이면 판의 첫 패턴은 등불 다섯 개가 한 줄로 내려오는 '등불 사선'입니다.
    if (lastPattern == null && !letterDone && tier == 0) return patterns.firstWhere((p) => p.name == '등불 사선');
    if (_wantBridge) return patterns.firstWhere((p) => p.name == '돌다리');
    // 문양이 뜨는 다리는 정한 간격(_wantBridge)으로만 내보냅니다. 안내 글을 읽을 틈도 이 간격으로 지킵니다.
    final pool = patterns
        .where((p) => p.tier <= tier && p.name != lastPattern && !(_seekLamp && p.name == '돌다리'))
        .toList();
    // 새 구간의 패턴이 더 자주 나오도록 가중치를 올립니다.
    int weight(Pattern p) => p.weight * (p.tier == tier && tier > 0 ? 2 : 1);
    var roll = _rng.nextInt(pool.fold(0, (s, p) => s + weight(p)));
    for (final p in pool) {
      roll -= weight(p);
      if (roll < 0) return p;
    }
    return pool.last;
  }

  /// 이 패턴 앞에 띄울 것. 때가 되지 않았거나 어울리지 않으면 null이고, 다음 패턴에서 다시 봅니다.
  PickupKind? _rollPickup(Pattern p) {
    if (practice != null || lesson != null || dist < _nextPickup) return null;
    // 다리에서는 고를 통로에 집중하게 하고, 밤배가 지나가는 동안은 비워 둡니다.
    if (p.items.any((i) => i.type == ItemType.deck)) return null;
    if (nightBoat && dist < _calmWater.$2) return null;
    if (!leaf && _itemRng.nextDouble() < .35) return p.items.any(_blocks) ? PickupKind.leaf : null;
    return p.items.any(_stoneTarget) ? PickupKind.stone : null;
  }

  /// 돌을 놓을 줄: 곧게 던졌을 때 가장 많이 치우는 줄. 같으면 그중 아무 데나.
  double _stoneLane(Iterable<Obstacle> group) {
    final fixed = [for (final o in group) if (o.kind == Kind.rock || (o.kind == Kind.log && o.vx == 0)) o];
    if (fixed.isEmpty) return laneX(.5);
    double mid(Obstacle o) => o.isRect ? o.x + o.w / 2 : o.x;
    int cleared(double x) => fixed.where((o) => gapTo(o, x, o.y) < 0).length;
    final most = fixed.map((o) => cleared(mid(o))).reduce(math.max);
    final lanes = [for (final o in fixed) if (cleared(mid(o)) == most) mid(o)];
    return lanes[_itemRng.nextInt(lanes.length)];
  }

  static bool _blocks(Item i) => i.type != ItemType.lantern;

  /// 돌로 치울 수 있고, 주울 때까지 같은 자리에 있는 것.
  static bool _stoneTarget(Item i) => i.type == ItemType.rock || (i.type == ItemType.log && i.vx == 0);

  /// 패턴 하나를 화면 위쪽에 내보냅니다. [mirror]와 [randomX]는 테스트에서 고정할 때 씁니다.
  /// [pickup]을 주면 그것을 먼저 띄우고 패턴은 [pickupLead]만큼 뒤에 내보냅니다.
  void spawnPattern(Pattern p, {bool? mirror, double? randomX, PickupKind? pickup}) {
    final flip = mirror ?? _rng.nextBool();
    final rx = _roll(.15, .85);
    final o0 = obs.length, l0 = lans.length, d0 = decks.length;
    randomX ??= rx;
    final rw = W - 2 * bank;
    final lead = pickup == null ? 0.0 : pickupLead;
    for (final it in p.items) {
      var f = it.x < 0 ? randomX : it.x;
      if (flip) f = 1 - f;
      final cx = laneX(f);
      final y = -40 - lead - it.dy;
      switch (it.type) {
        case ItemType.rock:
          obs.add(Obstacle.rock(cx, y, it.size, randomRockShape(rnd)));
        case ItemType.log:
          final w = it.size * rw;
          var x = (cx - w / 2).clamp(bank, W - bank - w).toDouble();
          if (it.vx == 0) x = _snapToBank(x, w);
          obs.add(Obstacle.log(x, y - 10, w, 20, flip ? -it.vx : it.vx));
        case ItemType.lantern:
          lans.add(Lantern(cx, y, _roll(0, 6)));
        case ItemType.whirl:
          obs.add(Obstacle.whirl(cx, y));
        case ItemType.pillar:
          obs.add(Obstacle.pillar(_snapToBank(cx - 13, 26), y - 6, 26, 46));
        case ItemType.deck:
          decks.add(Deck(y - 20, 40));
      }
    }
    for (var i = o0; i < obs.length; i++) {
      obs[i].look = section.theme.index;
    }
    for (var i = l0; i < lans.length; i++) {
      lans[i].look = section.theme.index;
    }
    for (var i = d0; i < decks.length; i++) {
      decks[i].look = section.theme.index;
    }
    if (l0 < lans.length && _wantBell()) {
      // 패턴에서 배가 가장 먼저 만나는(가장 아래) 등불에 다음 음의 방울을 답니다.
      var first = lans[l0];
      for (var i = l0 + 1; i < lans.length; i++) {
        if (lans[i].y > first.y) first = lans[i];
      }
      first.bell = bells.value;
      _lastBellAt = dist;
    }
    if (d0 < decks.length && _seekLamp) {
      // 두 통로에 달과 토끼 문양을 띄웁니다. 어느 쪽이 달인지는 다리마다 다릅니다.
      decks[d0].left = _rng.nextBool() ? lampMoon : lampRabbit;
      _lastBridgeAt = dist;
    }
    if (pickup != null) {
      final x = pickup == PickupKind.stone ? _stoneLane(obs.skip(o0)) : laneX(.2 + .6 * _itemRng.nextDouble());
      pickups.add(Pickup(pickup, x, -40));
      _nextPickup = dist + _itemRoll(pickupGap);
    }
    lastPattern = p.name;
    final gap = math.max(105, 230 - t * 1.1) * diff.sp;
    untilNext = p.length + gap + lead;
  }

  /// 때가 되었으면 패턴 대신 급류를 내보냅니다.
  bool _tryRapids() {
    if (practice != null || lesson != null || dist < _nextRapids) return false;
    if (_wantBridge || (nightBoat && dist < _calmWater.$2)) return false;
    // 구간 이름과 편지 안내가 나오는 동안은 피하고, 다음 구간에 닿기 전에 다 지나갈 수 있을 때만 내보냅니다.
    if (bannerT > 0) return false;
    if (secIdx > 0 && dist < sectionStartMeters(secIdx) + 20) return false;
    if (dist + (H + 100 + _rapidsLength) / 45 > sectionStartMeters(secIdx + 1)) return false;
    startRapids();
    return true;
  }

  /// 어느 빠르기에서나 [rapidsSeconds]초쯤 걸리는 길이(px).
  double get _rapidsLength => _baseSpeed * rapidsBoost * rapidsSeconds;
  double get _baseSpeed => math.min(diff.max, diff.s0 + t * diff.acc);

  /// 급류 하나를 화면 위쪽에 내보냅니다. 등불은 강을 좌우로 누비는 물결 모양으로 이어집니다.
  void startRapids() {
    final r = rapids = Rapids(-40, _rapidsLength);
    final turns = _itemRoll((1.0, 1.7)) * (_itemRng.nextBool() ? 1 : -1);
    final step = (r.length - 100 - 150) / (rapidsLanterns - 1);
    for (var i = 0; i < rapidsLanterns; i++) {
      final f = .5 + .34 * math.sin(2 * math.pi * turns * i / (rapidsLanterns - 1));
      lans.add(Lantern(laneX(f), r.y - 100 - i * step, i * .5)
        ..look = section.theme.index
        ..rapid = true);
    }
    _nextRapids = dist + r.length / 45 + _itemRoll(rapidsGap);
    // 느려지는 동안 다음 장애물이 배에 닿지 않도록 그만큼 더 띄웁니다.
    untilNext = r.length + math.max(105, 230 - t * 1.1) * diff.sp + 240;
    _showBanner(title: '급류', note: '등불을 따라가 보세요');
    bannerT = _bannerDur = 2; // 내려오는 등불을 오래 가리지 않게 짧게 보여 줍니다.
  }

  void _stepRapids(double v) {
    final r = rapids;
    if (r == null) return;
    r.y += v;
    if (r.tail > H + 40) rapids = null;
    if (phase.value != Phase.play) return;
    if (r.y > boatY + 20 && !r.entered) {
      r.entered = true;
      sfx.play('rapids.wav');
      Haptics.medium();
    }
    if (r.tail > boatY + 30 && !r.told) {
      r.told = true;
      if (r.got > 0) {
        _popup(W / 2, boatY - 90, r.got == rapidsLanterns ? '전부 모았어요!' : '등불 ${r.got}개', const Color(0xFFFFE6A0), size: 24);
      }
    }
  }

  /// 빠른 물살. 물 위에, 물체들 아래에 그립니다.
  void drawRapidsIn(Canvas c) {
    if (rapids case final r?) drawRapids(c, r, bank, W - bank, H, t, still: reduceMotion);
  }

  /// 강둑에 가까운 물체를 강둑에 붙입니다([edgeSnap] 참고).
  double _snapToBank(double x, double w) {
    if (x - bank < edgeSnap) return bank;
    if (W - bank - (x + w) < edgeSnap) return W - bank - w;
    return x;
  }

  double _dist(double ax, double ay, double bx, double by) =>
      math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by));

  /// 배(원)와 장애물 사이의 틈(px). 0보다 작으면 부딪힌 것입니다.
  double gapTo(Obstacle o, double bx, double by) {
    switch (o.kind) {
      case Kind.rock:
        return _dist(o.x, o.y, bx, by) - (o.r * .86 + boatRadius);
      case Kind.whirl:
        return _dist(o.x, o.y, bx, by) - whirlCore;
      case Kind.log:
      case Kind.pillar:
        final qx = bx.clamp(o.x, o.x + o.w).toDouble();
        final qy = by.clamp(o.y, o.y + o.h).toDouble();
        return _dist(qx, qy, bx, by) - boatRadius;
    }
  }

  // ---------- 진행 ----------

  @override
  void update(double dt) {
    super.update(dt);
    if (W == 0 || phase.value == Phase.pause) {
      _acc = 0;
      // 멈춘 화면을 한 번 그린 뒤에는 쉽니다. 멈춰 둔 동안 배터리를 쓰지 않습니다.
      if (phase.value == Phase.pause && !paused) pauseEngine();
      return;
    }
    if (_lessonWaiting) startLesson();
    _acc += math.min(dt, maxFrame);
    while (_acc >= step - 1e-9) {
      _acc -= step;
      _step(step);
    }
  }

  void _step(double dt) {
    t += dt;
    final ph = phase.value;
    if (ph == Phase.play) {
      final push = rapids?.holds(boatY) ?? false;
      rush = (rush + (push ? dt : -dt) / rapidsRamp).clamp(0, 1).toDouble();
      speed = (lesson?.speedFor(this) ?? _baseSpeed * (1 + (rapidsBoost - 1) * rush)) * _stepCalm(dt);
      inv = debugGod ? 1 : math.max(0, inv - dt);
      if (keyDir != 0 && spin == null) boatTx = (boatTx + keyDir * 380 * dt).clamp(bank + edgeReach, W - bank - edgeReach).toDouble();
      final px = boatX;
      if (spin case final s?) {
        _stepSpin(s, dt);
      } else {
        boatX += (boatTx - boatX) * math.min(1, dt * 13);
      }
      _whirlPull(dt);
      boatX = boatX.clamp(bank + 14, W - bank - 14).toDouble();
      _swingBell(dt, (boatX - px) / dt);
      final target = ((boatX - px) / dt * .0012).clamp(-.32, .32);
      tilt += (target - tilt) * math.min(1, dt * 10);
      if (lesson == null) dist += speed * dt / 45;
      final idx = sectionIndexAt(dist);
      if (idx != secIdx) _enterSection(idx);
      if (chainT > 0) {
        chainT -= dt;
        if (chainT <= 0) chain = 0;
      }
      ripT -= dt;
      if (ripT <= 0) {
        rips.add(Ripple(boatX, boatY + 10, 5, .55));
        ripT = .09;
      }
    } else if (ph == Phase.crash) {
      crashT += dt;
      speed *= math.pow(.15, dt);
      if (crashT > .9) _gameOver();
    } else {
      speed = 90;
      tilt *= .9;
      ripT -= dt;
      if (ripT <= 0 && ph == Phase.menu) {
        rips.add(Ripple(boatX, boatY + 10, 5, .4));
        ripT = .16;
      }
    }

    final v = speed * dt;
    flow += v;
    if (ph != Phase.play) _drift += v;
    if (ph == Phase.play && lesson == null) {
      untilNext -= v;
      if (untilNext <= 0 && !_waitForNightBoat() && !_tryRapids()) {
        final p = _pickPattern();
        spawnPattern(p, pickup: _rollPickup(p));
      }
    }
    _stepHouse(dt);
    _stepDock(dt);
    _stepChime(dt, v);
    secK = math.min(1, secK + dt / 2.5);
    bannerT = math.max(0, bannerT - dt);

    for (final s in streaks) {
      s.y += v * s.s;
      if (s.y > H + 50) {
        s.y = -50;
        s.x = rnd(bank, W - bank);
      }
    }
    for (final d in [...decorL, ...decorR]) {
      d.y += v;
      if (d.y > H + 60) {
        d.y -= H + 120;
        _rerollDecor(d);
      }
    }
    for (final p in props) {
      p.y += v;
    }
    for (final p in props) {
      if (p.y > H + 150) {
        p.y -= _propCycle[p.side < 0 ? 0 : 1];
        _rollProp(p);
      }
    }
    for (final r in rips) {
      r.y += v;
      r.r += 34 * dt;
      r.a -= dt * .9;
    }
    rips.removeWhere((r) => r.a <= 0);
    for (final o in obs) {
      o.y += v;
      _floatLog(o, dt);
    }
    obs.removeWhere((o) => o.y > H + 90 || (o.used && (o.left -= dt / .8) <= 0));
    for (final d in decks) {
      d.y += v;
    }
    decks.removeWhere((d) => d.y > H + 60);
    for (final l in lans) {
      // 등불도 장애물과 같은 속도로 흐릅니다. 속도가 다르면 화면 높이에 따라 패턴 모양이 바뀝니다.
      l.y += v;
      l.p += dt * 2;
      l.x = l.base + math.sin(l.p) * 8;
    }
    lans.removeWhere((l) => l.y > H + 40);
    _stepItems(dt, v);
    _stepRapids(v);
    for (final s in sparks) {
      s.x += s.vx * dt;
      s.y += s.vy * dt;
      s.vy += 60 * dt;
      s.life -= dt * 1.6;
    }
    sparks.removeWhere((s) => s.life <= 0);
    for (final p in popups) {
      p.y -= 34 * dt;
      p.life -= dt * 1.1;
    }
    popups.removeWhere((p) {
      if (p.life > 0) return false;
      p.tp.dispose();
      return true;
    });
    for (final f in flies) {
      f.p += dt * f.v * 2;
      f.y += math.sin(f.p * .7) * .3 - v * .15;
      if (f.y < -10) f.y = H + 10;
      if (f.y > H + 10) f.y = -10;
    }
    shake = math.max(0, shake - dt * 30);
    flash = math.max(0, flash - dt * 2.5);

    if (phase.value == Phase.play) _collide();
    _stepBridge(dt);
    if (phase.value == Phase.play) _stepPractice(dt);
    if (lesson case final l? when phase.value == Phase.play) _stepLesson(l, dt, v);
  }

  /// 떠다니는 통나무를 좌우로 움직입니다. 강둑에 닿으면 되돌아옵니다.
  void _floatLog(Obstacle o, double dt) {
    if (o.kind != Kind.log || o.vx == 0) return;
    o.x += o.vx * dt;
    if (o.x < bank) {
      o.x = bank;
      o.vx = -o.vx;
    }
    if (o.x + o.w > W - bank) {
      o.x = W - bank - o.w;
      o.vx = -o.vx;
    }
  }

  /// 소용돌이가 배와 근처 등불을 가운데로 끌어당깁니다.
  void _whirlPull(double dt) {
    for (final o in obs) {
      if (o.kind != Kind.whirl || o.used) continue;
      final d = _dist(o.x, o.y, boatX, boatY);
      if (spin == null && d < whirlPull && d > 1) {
        boatX += (o.x - boatX) / d * 420 * (1 - d / whirlPull) * dt;
      }
      for (final l in lans) {
        final dl = _dist(o.x, o.y, l.x, l.y);
        if (dl < whirlPull && dl > 1) l.base += (o.x - l.x) / dl * 70 * (1 - dl / whirlPull) * dt;
      }
    }
  }

  // ---------- 소용돌이에 빨려 들기(spin.dart) ----------

  /// 배를 잃는 대신 빙빙 돌다 튕겨 나갑니다. 연속은 끊깁니다.
  void _spinInto(Obstacle o) {
    spin = Spin(boatX - o.x, boatY - o.y, still: reduceMotion);
    _spinIn = o;
    chain = 0;
    chainT = 0;
    sfx.play('whirl.wav');
    Haptics.medium();
  }

  double _stepCalm(double dt) {
    final s = spin;
    return _calm = s != null && !s.tossing ? _calm * math.exp(-dt * 12) : math.min(1, _calm + dt / _calmBack);
  }

  void _stepSpin(Spin s, double dt) {
    final w = _spinIn!;
    s.tossing ? s.tossed += dt : s.time += dt;
    final (x, y) = s.at(w.x, w.y, boatY);
    boatX = boatTx = x;
    if (s.landed) {
      spin = _spinIn = null;
      inv = 1.1;
      _heldX = _fingerX;
      rips.addAll([Ripple(boatX, boatY + 8, 8, .9), Ripple(boatX, boatY + 8, 18, .6)]);
      _splash(boatX, boatY + 6, const Color(0xFFCFE6F5), 6);
      Haptics.light();
      lesson?.onSpun(this);
    } else if (!s.tossing && s.wound) {
      s.toss(x, y, _landing(w.x));
      w.used = true;
      _splash(x, y, const Color(0xFFCFE6F5), 12);
      sfx.play('splash.wav');
    }
  }

  /// 튕겨 나가 내려앉을 자리. 좌우와 거리는 그때그때 다르지만, 내려앉은 뒤 [need]초를 가만히 있어도
  /// 부딪히지 않는 자리에서만 고릅니다. 그런 자리가 없으면 가장 오래 버틸 수 있는 자리입니다.
  /// 되도록 가까운 자리를 쓰고, 가까운 데가 다 막혔을 때만 멀리 날아갑니다.
  double _landing(double from) {
    const need = .8, near = 170;
    final lo = bank + edgeReach, hi = W - bank - edgeReach;
    final spots = [
      for (final side in const [-1, 1])
        for (var d = 56.0 + _itemRoll((0, 8)); d < W; d += 8)
          if (from + side * d >= lo && from + side * d <= hi) from + side * d
    ];
    if (spots.isEmpty) return from.clamp(lo, hi).toDouble();
    final clear = _clearTimes(spots, tossTime, tossTime + need);
    final longest = clear.reduce(math.max);
    final good = [
      for (final (i, x) in spots.indexed)
        if (clear[i] >= math.min(longest, need)) x
    ];
    final close = good.where((x) => (x - from).abs() < near).toList();
    if (close.isNotEmpty) good.replaceRange(0, good.length, close);
    final left = good.where((x) => x < from).toList(), right = good.where((x) => x > from).toList();
    final to = left.isEmpty || (right.isNotEmpty && _itemRng.nextBool()) ? right : left;
    return to[_itemRng.nextInt(to.length)];
  }

  /// 배가 각 자리에 [from]초 뒤부터 가만히 있을 때, 처음 부딪힐 때까지의 시간. [until]초까지만 봅니다.
  List<double> _clearTimes(List<double> xs, double from, double until) {
    const tick = 1 / 40, margin = 8.0;
    final out = List.filled(xs.length, until - from);
    final full = _baseSpeed * (1 + (rapidsBoost - 1) * rush);
    final ahead = [
      for (final o in obs)
        if (o != _spinIn && !o.used && !o.gone) Obstacle.copy(o)
    ];
    var calm = _calm;
    for (var time = 0.0; time < until; time += tick) {
      calm = math.min(1, calm + tick / _calmBack);
      for (final o in ahead) {
        o.y += full * calm * tick;
        _floatLog(o, tick);
      }
      if (time < from) continue;
      for (final (i, x) in xs.indexed) {
        if (out[i] < until - from) continue;
        // 다른 소용돌이는 끌어당기는 범위까지 피합니다.
        final near = ahead.any(
            (o) => gapTo(o, x, boatY - 2) < (o.kind == Kind.whirl ? whirlPull - whirlCore : margin));
        if (near) out[i] = time - from;
      }
    }
    return out;
  }

  void _collide() {
    final bx = boatX, by = boatY - 2;
    // 도는 동안과 튀어 오른 동안에는 무엇에도 닿지 않습니다.
    if (spin != null) return;
    var hit = false;
    for (final o in obs) {
      if (o.gone || o.used) continue;
      final g = gapTo(o, bx, by);
      if (g < 0 && o.kind == Kind.pillar) _touchBridge(o);
      if (g < 0 && inv <= 0 && leaf) {
        _leafGuard(o);
        continue;
      }
      if (g < 0 && inv <= 0 && o.kind == Kind.whirl) {
        _spinInto(o);
        return;
      }
      if (g < 0 && inv <= 0) {
        o.gone = true;
        _hitBoat(switch (o.kind) {
          Kind.log => 'log',
          Kind.pillar => 'pillar',
          _ => 'rock',
        });
        hit = true;
        break;
      }
      if (o.kind == Kind.whirl) continue;
      // 아슬아슬 판정: 배 옆을 지나는 동안 가장 좁았던 틈을 기억했다가, 다 지나가면 판정합니다.
      final top = o.isRect ? o.y : o.y - o.r;
      final bottom = o.isRect ? o.y + o.h : o.y + o.r;
      if (bottom > by - 40 && top < by + 40) o.clear = math.min(o.clear, g);
      if (!o.judged && top > by + 14) {
        o.judged = true;
        if (o.clear >= 0 && o.clear < grazeGap) _graze();
      }
    }
    obs.removeWhere((o) => o.gone);
    // 부딪힌 순간에는 등불을 모으지 않습니다. 마지막 배를 잃는 순간 점수가 오르거나
    // 방금 끊긴 연속이 다시 1이 되는 일을 막습니다. 배가 살아 있으면 다음 순간에 모을 수 있습니다.
    if (!hit) {
      for (final l in lans) {
        if (!l.done && _dist(l.x, l.y, bx, by) < 28) {
          l.done = true;
          _collect(l);
        }
      }
      lans.removeWhere((l) => l.done);
    }
    // 연습은 구간 시작에서 출발하므로, 거기서부터 간 거리만 셉니다.
    final from = practice;
    score.value = (from == null ? dist : dist - sectionStartMeters(from)).floor() + bonus;
    if (phase.value == Phase.crash) _recordRun();
  }

  // ---------- 줍는 것(items.dart) ----------

  void _stepItems(double dt, double v) {
    leafT += dt;
    final playing = phase.value == Phase.play;
    for (final k in pickups) {
      k.y += v;
    }
    pickups.removeWhere((k) {
      if (playing && spin == null && _dist(k.x, k.y, boatX, boatY - 2) < pickupReach) {
        _pick(k);
        return true;
      }
      return k.y > H + 40;
    });
    stones.removeWhere((s) {
      final before = s.gone ~/ SkipStone.hop;
      s.y -= SkipStone.speed * dt;
      s.gone += SkipStone.speed * dt;
      if (s.gone ~/ SkipStone.hop > before) rips.add(Ripple(s.x, s.y, 7, .9));
      return s.y < -30 || (playing && _skipHit(s));
    });
  }

  void _pick(Pickup k) {
    // 튜토리얼에서 주운 것은 넣지 않아, 본 게임에서 처음 만날 때도 이름이 보입니다.
    if (lesson == null) store.markPicked(k.kind.index);
    Haptics.light();
    switch (k.kind) {
      case PickupKind.stone:
        // 배가 있는 자리에서 곧게 날아갑니다. 어디서 줍느냐가 곧 조준입니다.
        stones.add(SkipStone(boatX, boatY - 24));
        sfx.play('skip.wav');
      case PickupKind.leaf:
        leaf = true;
        leafT = 0;
        sfx.play('leaf.wav');
        _popup(boatX, boatY - 46, '연잎이 감싸 줘요', const Color(0xFFCDEFB4));
        lesson?.onLeaf(this);
    }
  }

  /// 돌에 닿은 바위와 통나무를 치웁니다. 다리 기둥에 부딪혀 돌이 튕겨 나갔으면 true.
  bool _skipHit(SkipStone s) {
    for (final o in obs) {
      // 화면에 보이기 전의 것은 치우지 않습니다.
      if (o.gone || o.kind == Kind.whirl || (o.isRect ? o.y + o.h : o.y + o.r) < 0 || gapTo(o, s.x, s.y) >= 0) continue;
      if (o.kind == Kind.pillar) {
        _splash(s.x, s.y, const Color(0xFFD5E6F2), 6);
        sfx.play('graze.wav', volume: .6);
        return true;
      }
      s.hits++;
      _sweep(o, s.x, 10 * s.hits, skipWord(s.hits));
      lesson?.onSkip(this);
    }
    obs.removeWhere((o) => o.gone);
    return false;
  }

  /// 연잎이 한 번 막아 줍니다. 바위와 통나무는 밀려나고, 기둥과 소용돌이는 지나갈 때까지 지켜 줍니다.
  void _leafGuard(Obstacle o) {
    leaf = false;
    lesson?.onLeaf(this);
    inv = 1.2;
    _splash(boatX, boatY, const Color(0xFF8CC77E), 16);
    if (o.kind == Kind.rock || o.kind == Kind.log) {
      _sweep(o, boatX, 15, '연잎');
    } else {
      sfx.play('splash.wav');
      Haptics.medium();
    }
  }

  /// 장애물 하나를 물보라와 함께 치우고 점수를 줍니다.
  void _sweep(Obstacle o, double x, int points, String word) {
    o.gone = true;
    final pts = points * mult;
    bonus += pts;
    final y = o.isRect ? o.y + o.h / 2 : o.y;
    _splash(x, y, const Color(0xFFCFE6F5), 14);
    _splash(x, y, o.kind == Kind.log ? const Color(0xFFA77B4E) : const Color(0xFF7D919E), 8);
    rips.add(Ripple(x, y, 16, 1));
    _popup(x, y - 14, '$word +$pts', const Color(0xFFD9F1FF), size: 20);
    sfx.play('splash.wav');
    Haptics.medium();
  }

  void _splash(double x, double y, Color color, int n) {
    for (var i = 0; i < n; i++) {
      final a = rnd(0, math.pi * 2), s = rnd(40, 150);
      sparks.add(Spark(x, y, math.cos(a) * s, math.sin(a) * s - 40, .9, color));
    }
  }

  /// 아직 한 번도 주워 보지 않은 것에 붙이는 이름.
  String? labelFor(PickupKind k) => store.picked(k.index) ? null : k.label;

  final _labels = <PickupKind, TextPainter>{};

  /// 강에 떠 있는 것. 처음 보는 것에는 이름도 함께 보여 줍니다.
  void drawPickups(Canvas c) {
    for (final k in pickups) {
      drawPickup(c, _scene?.art, k, t);
      final name = labelFor(k.kind);
      if (name == null) continue;
      final tp = _labels[k.kind] ??= TextPainter(
        text: TextSpan(
          text: name,
          style: const TextStyle(
            fontFamily: 'Jua',
            fontSize: 15,
            color: Color(0xFFFFF1CF),
            shadows: [Shadow(color: Color(0xCC000000), blurRadius: 5)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = k.x.clamp(tp.width / 2 + 6, W - tp.width / 2 - 6).toDouble();
      tp.paint(c, Offset(x - tp.width / 2, k.y + 18));
    }
  }

  void drawStones(Canvas c) {
    for (final s in stones) {
      drawSkipStone(c, _scene?.art, s);
    }
  }

  /// 배를 감싸는 연잎 그릇. 배보다 먼저 한 번, 배를 그린 다음 앞쪽([front])을 한 번 그립니다.
  void drawLeaf(Canvas c, {bool front = false}) {
    if (!leaf || phase.value == Phase.crash) return;
    final grow = Curves.easeOutBack.transform((leafT / .35).clamp(0, 1).toDouble());
    final art = _scene?.art;
    if (art != null) {
      // 배와 함께 오르내리고 기울어, 배가 그릇 안에서 따로 놀지 않습니다.
      final (x, y, tilt, _) = boatPose();
      drawLeafCup(c, art, x, y + 5, 42 * grow, front: front, rot: tilt * .6);
    } else if (!front) {
      drawLotusLeaf(c, boatX, boatY + 8, 42 * grow, 1, t);
    }
  }

  /// 기둥에 닿으면 그 기둥의 다리에는 등이 걸리지 않습니다(무적 시간에 스쳐도 마찬가지).
  void _touchBridge(Obstacle pillar) {
    for (final d in decks) {
      if ((d.y + 14 - pillar.y).abs() < 2) d.touched = true;
    }
  }

  /// 창문 중심에서 별이 내려앉는 중심까지(그림 기준).
  static const _starLanding = Offset(0, (houseStarY - houseWindowY) * houseDrawW / houseArtW);

  void _stepHouse(double dt) {
    final f = starFly;
    if (f != null) {
      f.t += dt;
      final p = housePos();
      if (p != null) f.to = p + _starLanding;
      if (f.t >= StarFlight.dur) {
        // 별이 창문에 닿으면 날아온 별을 감추고 켜진 집으로 바꿉니다. 그림은 같은 별이라 바로 바꿔도 튀지 않습니다.
        starFly = null;
        houseLight = _scene != null ? 1 : math.max(houseLight, .01);
        houseFlash = 1;
        sfx.play('star.wav');
        Haptics.light();
      }
    }
    if (houseFlash > 0) houseFlash = math.max(0, houseFlash - dt / .7);
    if (houseLight > 0 && houseLight < 1) houseLight = math.min(1, houseLight + dt / .5);
    if (houseBlink >= 0) {
      // 뱃고동 "뿌뿌"의 두 번째 소리에 맞춘 진동. 소리를 꺼도 두 번을 느낄 수 있습니다.
      final before = houseBlink;
      houseBlink += dt;
      if (before < .42 && houseBlink >= .42 && phase.value == Phase.play) Haptics.light();
    }
    // 지난 판에 별을 단 집: 배가 가까워지면 뱃고동이 두 번 울리고 창문이 두 번 깜박입니다.
    if (houseBlink < 0 && starsAtStart >= firstLetter.goal && phase.value == Phase.play) {
      final p = housePos();
      if (p != null && p.dy > boatY - 150) {
        houseBlink = 0;
        sfx.play('horn.wav');
        Haptics.light();
      }
    }
  }

  /// 뱃머리 방울: 배가 옆으로 빠르게 방향을 바꾸면 반대로 흔들렸다가 제자리로 돌아옵니다(감쇠 진자).
  void _swingBell(double dt, double vx) {
    final acc = dt > 0 ? (vx - _prevVx) / dt : 0.0;
    _prevVx = vx;
    bellVel += (-55 * bellAng - 4.5 * bellVel - acc * .0016) * dt;
    bellAng = (bellAng + bellVel * dt).clamp(-.85, .85).toDouble();
  }

  void _stepChime(double dt, double v) {
    if (phase.value != Phase.play) {
      bellVel += (-55 * bellAng - 4.5 * bellVel) * dt;
      bellAng += bellVel * dt;
    }
    if (chimeRing >= 0) chimeRing += dt;
    for (final r in chimeRings) {
      r.y += v;
      if (r.delay > 0) {
        r.delay -= dt;
      } else {
        r.t += dt;
      }
    }
    chimeRings.removeWhere((r) => r.t > ChimeRing.life);
    // 소리를 되찾은 풍경: 배가 어귀를 지날 때마다 세 음이 짧게 울리고, 물 위에 크기가 다른 고리 세 개가 번집니다.
    final c = _chime();
    if (c != null && isDone(1) && phase.value == Phase.play && c.$2 != _chimeRungIdx && c.$1.dy > boatY - 170) {
      _chimeRungIdx = c.$2;
      chimeRing = 0;
      sfx.play('chime.wav');
      _chimeRings(c.$1.dx - 4, c.$1.dy + 46);
    }
  }

  /// 세 음에 맞춰 작은 고리, 중간 고리, 큰 고리를 차례로 띄웁니다(chime.wav의 음 간격과 같음).
  void _chimeRings(double x, double y) {
    for (var i = 0; i < 3; i++) {
      chimeRings.add(ChimeRing(x, y, 12.0 + 8 * i, delay: i * .28));
    }
  }

  /// 창문 밝기(0~1). 깜박이는 중이면 두 번 꺼졌다 켜집니다.
  double get windowGlow {
    var g = houseLight;
    final b = houseBlink;
    if (b >= 0 && b < 1.2) {
      final off = (b > .1 && b < .32) || (b > .58 && b < .8);
      g = off ? .15 : 1.25;
    }
    return g;
  }

  void _collect(Lantern l) {
    final before = chainT > 0 ? mult : 1;
    chain = chainT > 0 ? chain + 1 : 1;
    chainT = chainWindow;
    maxChain = math.max(maxChain, chain);
    got++;
    final pts = 10 * mult;
    bonus += pts;
    sfx.play('coin${(chain - 1) % 8}.wav');
    // 배율이 오르는 순간에는 조금 더 또렷하게 한 번만 울립니다.
    mult > before ? Haptics.light() : Haptics.tick();
    // 급류에서는 등불이 잇달아 와서 숫자가 겹치므로, 다 지나간 뒤 모은 수만 알려 줍니다.
    if (!l.rapid) _popup(l.x, l.y - 18, '+$pts', const Color(0xFFFFD27A));
    if (mult > before) {
      _popup(boatX, boatY - 50, '연속 ×$mult', const Color(0xFFFFE2A8), size: 24);
      sfx.play('combo.wav');
    }
    for (var i = 0; i < 14; i++) {
      final a = rnd(0, math.pi * 2), s = rnd(40, 140);
      sparks.add(Spark(l.x, l.y, math.cos(a) * s, math.sin(a) * s - 40, 1, const Color(0xFFFFD27A)));
    }
    if (lesson case final lesson?) return lesson.onCollect(this);
    if (practice == null) lanterns++;
    if (l.rapid) rapids?.got++;
    if (!letterDone) _addStar();
    if (l.bell >= 0 && activeLetter == 1 && l.bell == bells.value) _addBell(l);
  }

  /// 첫 편지에 등불 하나를 더합니다. 진행도는 바로 저장해, 판을 그만둬도 남습니다.
  /// 다섯 번째면 별빛이 배에서 창문으로 날아갑니다. 점수 보너스는 따로 없습니다.
  void _addStar() {
    stars.value++;
    store.letterStars = stars.value;
    if (!letterDone) return;
    final p = housePos();
    starFly = StarFlight(Offset(boatX, boatY - 24), p == null ? Offset(bank * .5, -30) : p + _starLanding);
    _popup(W / 2, boatY - 90, '창문에 별이 켜졌어요', const Color(0xFFFFE6A0), size: 22);
  }

  /// 방울 등불을 모았습니다. 그 음이 울리고, 세 음을 다 찾으면 풍경 소리가 한 번에 울립니다.
  void _addBell(Lantern l) {
    bells.value++;
    store.setLetterProgress(1, bells.value);
    final n = bells.value;
    if (n >= secondLetter.goal) {
      sfx.play('chime.wav');
      Haptics.light();
      _chimeRings(boatX, boatY - 4);
      _popup(W / 2, boatY - 90, '풍경이 소리를 되찾았어요', const Color(0xFFFFE6A0), size: 22);
    } else {
      sfx.play('bell$n.wav');
      chimeRings.add(ChimeRing(l.x, l.y + 6, 12.0 + 8 * (n - 1)));
      _popup(l.x, l.y - 34, '풍경 소리 $n/${secondLetter.goal}', const Color(0xFFBFE6FF));
    }
  }

  /// 연꽃 못 어귀의 처마와 풍경. 소리를 되찾기 전에는 조용히 매달려 있습니다.
  void drawChime(Canvas c) {
    final p = chimePos();
    if (p != null) {
      final r = chimeRing;
      // 울릴 때 크게 흔들렸다가 잦아듭니다. 평소에는 바람에 아주 조금 흔들립니다.
      final swing = isDone(1)
          ? (r >= 0 ? .45 * math.exp(-r * 1.6) * math.sin(r * 9) : 0) + .05 * math.sin(t * 1.7)
          : .015 * math.sin(t * 1.3);
      drawChimeEave(c, p.dx, p.dy, W, swing.toDouble(), isDone(1));
    }
    for (final ring in chimeRings) {
      if (ring.delay > 0) continue;
      final k = ring.t / ChimeRing.life;
      final rr = ring.size * (.35 + .65 * Curves.easeOutCubic.transform(k.clamp(0, 1).toDouble()));
      c.drawOval(
          Rect.fromCenter(center: Offset(ring.x, ring.y), width: rr * 2.4, height: rr * .95),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = rgba(255, 226, 160, .8 * (1 - k)));
    }
  }

  /// 방울 등불의 방울(등불 아래에 매달림)과, 알아보기 쉽게 퍼지는 작은 빛 고리.
  void drawLanternBells(Canvas c, {double Function(Lantern)? bob}) {
    for (final l in lans) {
      if (l.bell < 0) continue;
      final y = l.y + (bob?.call(l) ?? 0);
      final pulse = (t * .9 + l.p * .1) % 1;
      c.drawCircle(
          Offset(l.x, y),
          20 + 14 * pulse,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = rgba(190, 236, 255, .55 * (1 - pulse)));
      drawHangingBell(c, l.x, y + 15, math.sin(t * 3.2 + l.p) * .25, 1, r: 5);
    }
  }

  void _graze() {
    grazes++;
    final pts = 5 * mult;
    bonus += pts;
    _popup(boatX, boatY - 40, '아슬아슬 +$pts', const Color(0xFFBFE6FF));
    sfx.play('graze.wav', volume: .8);
    Haptics.light();
  }

  void _popup(double x, double y, String text, Color color, {double size = 18}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Jua',
          fontFamilyFallback: const ['GowunDodum'],
          fontSize: size,
          color: color,
          shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 6)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // 강가에서도 글자가 화면 밖으로 잘리지 않게 합니다.
    final half = tp.width / 2 + 6;
    popups.add(Popup(half * 2 < W ? x.clamp(half, W - half).toDouble() : W / 2, y, tp));
  }

  void _hitBoat(String kind) {
    _saveLanterns();
    // 튜토리얼에서는 배를 잃지 않습니다.
    if (lesson case final l?) {
      l.onHit();
      _popup(W / 2, boatY - 90, '괜찮아요, 다시 해 봐요', const Color(0xFFBFE6FF), size: 20);
    } else {
      lives.value--;
    }
    flash = reduceMotion ? .35 : 1;
    chain = 0;
    chainT = 0;
    if (lives.value > 0) {
      inv = 1.8;
      shake = reduceMotion ? 0 : 7;
      sfx.play('hit.wav');
      Haptics.medium();
      for (var i = 0; i < 10; i++) {
        final a = rnd(0, math.pi * 2), s = rnd(40, 120);
        sparks.add(Spark(boatX, boatY, math.cos(a) * s, math.sin(a) * s - 30, .8, const Color(0xFFCFE6F5)));
      }
    } else {
      phase.value = Phase.crash;
      crashT = 0;
      shake = reduceMotion ? 0 : 8;
      cause = kind;
      sfx.play('over.wav');
      Haptics.heavy();
    }
  }

  /// 마지막 배를 잃은 순간 최고 기록과 경험치를 저장합니다. 결과 화면이 나오기 전에 앱이 꺼져도 남습니다.
  void _recordRun() {
    // 연습은 편지 진행만 남깁니다. 진행도는 모을 때 이미 저장했습니다.
    if (practice != null) return;
    final s = score.value;
    newBest = s > best.value && s > 0;
    if (newBest) store.setBest(diff.id, s);
    final r = reward = RunReward(xpBefore: xp, gain: math.max(0, s));
    store.xp = r.xpAfter;
  }

  void _gameOver() {
    _clearRiver();
    if (practice != null) {
      phase.value = Phase.over;
      return;
    }
    if (newBest) {
      best.value = score.value;
      Future.delayed(const Duration(milliseconds: 300), () => sfx.play('best.wav'));
    }
    _showReward();
    // 엽서까지 본 뒤에 한 판을 마치면 후일담이 옵니다. 답장과 엽서에 바로 이어지지 않게 한 판을 사이에 둡니다.
    if (store.news == newsNone && replySeen(letters.length - 1) && lanterns >= dockLightsAt) store.news = newsArrived;
    phase.value = Phase.over;
  }

  /// 쌓은 경험치를 화면에 반영합니다. 레벨이 오르면 소리를 내고, 새 배를 얻으면 그 그림을 미리 읽어 둡니다.
  void _showReward() {
    final r = reward;
    if (r == null) return;
    xp = r.xpAfter;
    level.value = r.levelAfter;
    if (r.newBoat != null) art?.boats(boatTier).catchError((_) {});
    if (r.leveledUp) {
      Future.delayed(Duration(milliseconds: newBest ? 1100 : 500), () {
        sfx.play('levelup.wav');
        Haptics.light();
      });
    }
  }

  // ---------- 그리기 ----------

  Color _mix(Color a, Color b) => Color.lerp(a, b, secK)!;

  Paint _waterPaint() {
    if (_water == null || _waterK != secK) {
      final from = _fromSection.water, to = section.water;
      _water = Paint()
        ..shader = Gradient.linear(Offset.zero, Offset(0, H),
            [for (var i = 0; i < 3; i++) Color.lerp(from[i], to[i], secK)!], const [0, .55, 1]);
      _waterK = secK;
    }
    return _water!;
  }

  /// 배의 그릴 위치, 기울기, 투명도. 부딪혀 가라앉는 중이거나 무적으로 깜빡일 때를 반영합니다.
  (double x, double y, double tilt, double alpha) boatPose() {
    if (phase.value == Phase.crash) {
      return (boatX, boatY + crashT * 10, tilt + crashT * 1.4, math.max(0, 1 - crashT * .9));
    }
    if (spin case final s?) {
      final (x, y) = s.at(_spinIn!.x, _spinIn!.y, boatY);
      return (x, y - s.lift, s.tilt, 1);
    }
    final blink = !debugGod && inv > 0 && (inv * 8).floor().isOdd;
    return (boatX, boatY + math.sin(t * 3) * 1.5, tilt + math.sin(t * 2.2) * .03, blink ? .3 : 1);
  }

  /// 도는 배의 크기와 도는 모습을 [draw]에 입힙니다. 튀어 오른 동안에는 물에 그림자를 남깁니다.
  void drawSpinning(Canvas c, void Function() draw) {
    final s = spin;
    if (s == null) return draw();
    final (x, y, _, _) = boatPose();
    if (s.lift > 0) {
      final k = 1 - s.lift / 90;
      c.drawOval(Rect.fromCenter(center: Offset(x, y + s.lift + 12), width: 44 * k, height: 13 * k),
          Paint()..color = rgba(3, 14, 22, .34));
    }
    c.save();
    c.translate(x, y);
    c.scale(s.scale * s.face, s.scale);
    c.translate(-x, -y);
    draw();
    c.restore();
  }

  /// 소용돌이 하나. 배를 놓아 준 뒤에는 작아지며 사라집니다.
  void drawWhirling(Canvas c, Obstacle o, void Function(double x, double y) draw) {
    if (o.left >= 1) return draw(o.x, o.y);
    final k = math.max(.001, o.left);
    c.save();
    c.translate(o.x, o.y);
    c.scale(k);
    draw(0, 0);
    c.restore();
  }

  @override
  void render(Canvas canvas) {
    final c = canvas;
    if (W == 0) return;
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, W, H));
    if (shake > 0) {
      // 흔들리는 만큼 살짝 키워, 밀린 쪽 가장자리가 비지 않게 합니다.
      c.translate(W / 2 + rnd(-shake, shake), H / 2 + rnd(-shake, shake));
      c.scale(1 + 2 * (shake + 1) / math.min(W, H));
      c.translate(-W / 2, -H / 2);
    }
    final scene = _scene;
    if (scene != null) {
      scene.drawWorld(c, this);
    } else {
      _drawWorldPlain(c);
    }
    _drawStarFlight(c);
    if (phase.value == Phase.play || phase.value == Phase.pause) lesson?.draw(c, this);
    final kp = Paint();
    for (final s in sparks) {
      kp.color = s.color.withValues(alpha: s.life.clamp(0, 1).toDouble());
      c.drawCircle(Offset(s.x, s.y), 2.4, kp);
    }
    for (final p in popups) {
      // 글자 크기만 한 작은 레이어로 투명도를 줍니다. 화면 전체 레이어보다 훨씬 가볍습니다.
      final r = Rect.fromCenter(center: Offset(p.x, p.y), width: p.tp.width + 16, height: p.tp.height + 16);
      c.saveLayer(r, Paint()..color = rgba(0, 0, 0, p.life.clamp(0, 1).toDouble()));
      p.tp.paint(c, Offset(p.x - p.tp.width / 2, p.y - p.tp.height / 2));
      c.restore();
    }
    c.restore();
    _drawBanner(c);
    // 튜토리얼에서는 건너뛰기 버튼과 겹치므로 연속 표시를 그리지 않습니다.
    if (phase.value == Phase.play && chain >= 2 && lesson == null) {
      scene != null
          ? scene.drawChainBadge(c, this)
          : drawChainBadge(c, W, chain, mult, chainT / chainWindow);
    }
    if (flash > 0) {
      c.drawRect(
          Rect.fromLTWH(0, 0, W, H),
          Paint()
            ..shader = Gradient.radial(Offset(W / 2, H / 2), math.max(W, H) * .75,
                [const Color(0x00E5432F), rgba(229, 67, 47, .55 * flash)], const [.4, 1]));
    }
    super.render(c);
  }

  /// 별 창문 집. 강둑 위, 강 쪽으로 조금 나와 있습니다(판정 없음).
  /// 그림이 있으면 꺼진 집 위에 켜진 집을 밝기만큼 겹쳐 그립니다. 깜박일 때도 같은 자리에서 두 장을 바꿉니다.
  void drawHouse(Canvas c) {
    final p = housePos();
    if (p == null) return;
    final g = windowGlow;
    final art = _scene?.art;
    if (art == null) {
      drawStarHouse(c, p.dx, p.dy, g, t, scale: 1.2);
      return;
    }
    final th = themes[ThemeId.moonlight.index];
    const s = houseDrawW / houseArtW;
    final dst = Rect.fromLTWH(p.dx - houseWindowX * s, p.dy - houseWindowY * s, houseDrawW, houseArtH * s);
    drawImageIn(c, art.of(th, 'house_off'), dst, 1);
    drawImageIn(c, art.of(th, 'house_on'), dst, math.min(1, g));
    // 창 밖으로 번지는 불빛. 켜진 뒤에는 은은하게 숨 쉬고, 별이 닿은 순간과 깜박일 때는 밝아집니다.
    final breathe = .8 + .2 * math.sin(t * 2.2);
    drawGlow(c, p.dx, p.dy, 30 + 16 * houseFlash, math.min(g, 1) * .32 * breathe + math.max(0, g - 1) * 1.2 + houseFlash * .6);
  }

  void _drawStarFlight(Canvas c) {
    final f = starFly;
    if (f == null) return;
    final p = f.pos;
    final k = f.t / StarFlight.dur;
    // 지나간 자리에 남는 작은 빛
    for (var i = 1; i <= 6; i++) {
      final back = StarFlight(f.from, f.to)..t = math.max(0, f.t - i * .045);
      final q = back.pos;
      drawGlow(c, q.dx, q.dy, 10 - i * 1.2, .5 - i * .07);
    }
    final art = _scene?.art;
    if (art == null) {
      drawGlow(c, p.dx, p.dy, 26, .9);
      drawStar(c, p.dx, p.dy, 9 + 3 * math.sin(k * math.pi), const Color(0xFFFFF1C2), rot: k * 2.5);
      return;
    }
    // 날아가며 한 바퀴 돌고 커졌다가, 창문의 별과 같은 크기·방향(꼭짓점 위)으로 내려앉습니다.
    drawGlow(c, p.dx, p.dy, 26, .9 - .4 * k);
    const land = houseStarW * houseDrawW / houseArtW;
    c.save();
    c.translate(p.dx, p.dy);
    c.rotate((1 - Curves.easeOutCubic.transform(k)) * math.pi * 4 / 5);
    drawImageCentered(c, art.of(themes[ThemeId.moonlight.index], 'star'), Offset.zero, land + 12 * math.sin(k * math.pi), 1);
    c.restore();
  }

  /// 그림 파일 없이 코드로만 그리는 강(테스트와 그림을 못 읽었을 때).
  void _drawWorldPlain(Canvas c) {
    c.drawRect(Rect.fromLTWH(-10, -10, W + 20, H + 20), _waterPaint());
    drawMoonShimmer(c, W, H, t, bank);
    final sp = Paint()
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (final s in streaks) {
      sp.color = rgba(170, 215, 240, s.a);
      c.drawLine(Offset(s.x, s.y), Offset(s.x, s.y + s.l), sp);
    }
    final rp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final r in rips) {
      rp.color = rgba(200, 232, 255, r.a * .55);
      c.drawOval(Rect.fromCenter(center: Offset(r.x, r.y), width: r.r * 3, height: r.r * 1.1), rp);
    }
    drawRapidsIn(c);
    for (final o in obs) {
      if (o.kind == Kind.whirl) drawWhirling(c, o, (x, y) => drawWhirl(c, x, y, t));
    }
    drawGates(c);
    for (final o in obs) {
      switch (o.kind) {
        case Kind.rock:
          drawRock(c, o.x, o.y, o.r, o.shape, t);
        case Kind.log:
          drawLog(c, o.x, o.y, o.w, o.h);
        case Kind.pillar:
          drawPillar(c, o.x, o.y, o.w, o.h, t);
        case Kind.whirl:
          break;
      }
    }
    for (final l in lans) {
      drawLantern(c, l.x, l.y, 1, t + l.p);
    }
    drawLanternBells(c);
    drawPickups(c);
    drawLeaf(c);
    final (bx, by, bt, ba) = boatPose();
    drawSpinning(c, () {
      drawBoat(c, bx, by, bt, ba, t);
      if (deco.value == decoStar) drawSailStar(c, bx, by, bt, ba, sailX: 5, sailY: -8, r: 4.5);
      if (deco.value == decoBell) drawBoatBell(c, bx, by, bt, ba, bellAng);
      if (deco.value == decoRabbit) drawSailRabbit(c, bx, by, bt, ba, sailX: 5, sailY: -8, r: 5);
    });
    drawStones(c);
    for (final d in decks) {
      drawDeck(c, W, d.y, d.h, t);
      drawBridgeLamp(c, d, Offset(W / 2, d.y + d.h - 2));
    }
    drawBanks(c, W, H, bank, flow, t, decorL, decorR, _mix(_fromSection.bank, section.bank),
        _mix(_fromSection.shore, section.shore));
    drawHouse(c);
    drawDock(c);
    drawChime(c);
    drawNightBoatIn(c);
    for (final f in flies) {
      final a = (.35 + .35 * math.sin(f.p * 3)).clamp(0, 1).toDouble();
      drawGlow(c, f.x, f.y, 7, a);
      c.drawRect(Rect.fromLTWH(f.x - 1, f.y - 1, 2, 2), Paint()..color = rgba(255, 243, 176, a));
    }
  }

  void _drawBanner(Canvas c) {
    final tp = _banner;
    if (tp == null || bannerT <= 0) return;
    final shown = _bannerDur - bannerT;
    final a = (shown < .4 ? shown / .4 : (bannerT < .6 ? bannerT / .6 : 1.0)).clamp(0, 1).toDouble();
    final y = H * .2 - (1 - a) * 10;
    final box = Rect.fromCenter(center: Offset(W / 2, y), width: tp.width + 44, height: tp.height + 20);
    c.saveLayer(box.inflate(4), Paint()..color = rgba(0, 0, 0, a));
    final r = RRect.fromRectAndRadius(box, const Radius.circular(16));
    c.drawRRect(r, Paint()..color = const Color(0x9906121B));
    tp.paint(c, Offset(W / 2 - tp.width / 2, y - tp.height / 2));
    c.restore();
  }
}
