// 그림 파일(에셋)로 강을 그립니다. 게임 진행(충돌, 점수)과는 상관없이 보이는 모습만 담당합니다.
//
// 성능을 위해
// - 그림은 시작 전에 모두 풀어 둔 것(art.dart)을 씁니다.
// - 같은 그림이 여러 개 나오는 빛 번짐, 잔물결, 반딧불은 drawAtlas로 한 번에 그립니다.
// - 투명도는 레이어를 만들지 않고 Paint의 알파로 줍니다.
// - 연속 배지 글자는 숫자가 바뀔 때만 다시 만듭니다.
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import 'art.dart';
import 'game.dart';
import 'letters.dart' show decoBell, decoRabbit, decoStar;
import 'paint.dart' show drawBoatBell, drawDeck, drawPillar, drawSailRabbit, drawSailStar;
import 'theme.dart';
import 'whirl.dart';

/// 그리는 크기(논리 px). tool/prepare_art.py는 이 크기의 약 3배로 그림을 줄여 둡니다.
/// 충돌 판정(game.dart)은 바꾸지 않았고, 예전 코드 그림과 거의 같은 크기입니다.
const boatDrawW = 56.0; // 예전 배 몸통 폭 52
const lanternDrawH = 30.0; // 예전 등불 몸통 높이 24 + 위아래 뚜껑
const rockDrawK = 2.44; // 바위 그림 폭 = 반지름 × 2.44 (예전 지름 = 반지름 × 2)
const logDrawH = 26.0; // 통나무 판정 높이 20보다 위아래로 3px씩 큼

class Scene {
  Scene(this.art);

  final Art art;

  /// 돛에 다는 별(첫 편지 선물).
  late final _star = art.of(themes[ThemeId.moonlight.index], 'star');

  final _p = Paint()..filterQuality = FilterQuality.medium;
  final _atlas = Paint()..filterQuality = FilterQuality.medium;
  final _line = Paint()..strokeCap = StrokeCap.round;
  final _fill = Paint();

  // drawAtlas용 목록. 매 프레임 새로 만들지 않고 다시 씁니다.
  final _xf = <RSTransform>[];
  final _rects = <Rect>[];
  final _colors = <Color>[];

  TextPainter? _chainBig, _chainSmall;
  int _chainKey = -1;

  static Rect _full(Image i) => Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble());
  static double _aspect(Image i) => i.height / i.width;
  static Color _white(double a) => Color.fromRGBO(255, 255, 255, a.clamp(0, 1).toDouble());

  /// 그림 하나를 가운데 기준으로 그립니다. [pivot]은 회전 중심의 세로 위치(-.5 위쪽, 0 가운데, .5 아래쪽).
  void _sprite(Canvas c, Image img, double cx, double cy, double w,
      {double? h, double a = 1, double rot = 0, bool flip = false, double pivot = 0, BlendMode blend = BlendMode.srcOver}) {
    if (a <= 0) return;
    final hh = h ?? w * _aspect(img);
    _p
      ..color = _white(a)
      ..blendMode = blend;
    if (rot == 0 && !flip) {
      c.drawImageRect(img, _full(img), Rect.fromCenter(center: Offset(cx, cy), width: w, height: hh), _p);
    } else {
      final py = cy + pivot * hh;
      c.save();
      c.translate(cx, py);
      if (rot != 0) c.rotate(rot);
      if (flip) c.scale(-1, 1);
      c.drawImageRect(img, _full(img), Rect.fromCenter(center: Offset(0, -pivot * hh), width: w, height: hh), _p);
      c.restore();
    }
    _p.blendMode = BlendMode.srcOver;
  }

  void _beginAtlas() {
    _xf.clear();
    _rects.clear();
    _colors.clear();
  }

  void _addAtlas(Image img, double cx, double cy, double w, double a) {
    final k = w / img.width;
    _xf.add(RSTransform.fromComponents(
        rotation: 0, scale: k, anchorX: img.width / 2, anchorY: img.height / 2, translateX: cx, translateY: cy));
    _rects.add(_full(img));
    _colors.add(_white(a));
  }

  void _flushAtlas(Canvas c, Image img, {BlendMode blend = BlendMode.srcOver}) {
    if (_xf.isEmpty) return;
    _atlas.blendMode = blend;
    c.drawAtlas(img, _xf, _rects, _colors, BlendMode.modulate, null, _atlas);
  }

  // ---------------------------------------------------------------- 강

  void drawWorld(Canvas c, RiverGame g) {
    final to = g.theme, from = g.fromTheme;
    final k = g.secK;
    final fade = from != to && k < 1;

    // 강둑 바깥 바탕색
    _fill.color = fade ? Color.lerp(from.bankFill, to.bankFill, k)! : to.bankFill;
    c.drawRect(Rect.fromLTWH(0, 0, g.W, g.H), _fill);

    _water(c, g, to, 1);
    if (fade) _water(c, g, from, 1 - k);
    _waterFx(c, g, to, fade ? k : 1);
    if (fade) _waterFx(c, g, from, 1 - k);
    g.drawRapidsIn(c);
    _waterEdge(c, g, _fill.color);
    _glints(c, g, fade ? Color.lerp(from.glint, to.glint, k)! : to.glint);
    _ripples(c, g);

    _banks(c, g, to, 1);
    if (fade) _banks(c, g, from, 1 - k);
    _props(c, g);
    g.drawHouse(c);
    g.drawDock(c);
    g.drawChime(c);
    g.drawNightBoatIn(c);

    for (final o in g.obs) {
      if (o.kind != Kind.whirl) continue;
      final th = themes[o.look];
      drawWhirlArt(c, art.of(th, 'whirl'), art.common('fx/whirl_hole'), art.of(th, 'whirl_petal'), o.x, o.y, g.t);
    }
    g.drawGates(c);
    for (final o in g.obs) {
      final th = themes[o.look];
      switch (o.kind) {
        case Kind.rock:
          _rock(c, g, o, th);
        case Kind.log:
          _log(c, art.of(th, 'log'), o);
        case Kind.pillar:
          drawPillar(c, o.x, o.y, o.w, o.h, g.t, stone: th.stone);
        case Kind.whirl:
          break;
      }
    }
    _lanterns(c, g);
    g.drawLanternBells(c, bob: (l) => math.sin(g.t * 2 + l.p) * 1.2);
    g.drawPickups(c);
    g.drawLeaf(c);
    _boat(c, g, to, from, fade ? k : 1);
    g.drawStones(c);
    for (final d in g.decks) {
      _deck(c, g, d);
    }
    _fireflies(c, g);
  }

  /// 수면: 강폭보다 조금 넓게 깔고 흐름에 맞춰 위아래로 이어 그립니다.
  void _water(Canvas c, RiverGame g, RiverTheme t, double a) {
    if (a <= 0) return;
    final img = art.of(t, 'water');
    final rw = g.W - 2 * g.bank;
    final w = math.min(g.W, rw + 2 * _waterOver);
    final th = w * _aspect(img);
    final x0 = (g.W - w) / 2;
    _p.color = _white(a);
    for (var y = g.flow % th - th; y < g.H; y += th) {
      // 0.5px 겹쳐 그려 이음새에 머리카락 같은 틈이 생기지 않게 합니다.
      c.drawImageRect(img, _full(img), Rect.fromLTWH(x0, y, w, th + .5), _p);
    }
  }

  /// 넓은 화면(폴더블, 태블릿)에서 수면 그림이 끝나는 곳을 강둑 색으로 서서히 덮어, 곧은 경계선이 보이지 않게 합니다.
  void _waterEdge(Canvas c, RiverGame g, Color bank) {
    final x = g.bank - _waterOver;
    if (x <= 0) return;
    final clear = bank.withValues(alpha: 0);
    for (final (from, to) in [(x - 1, x + _waterOver), (g.W - x + 1, g.W - x - _waterOver)]) {
      c.drawRect(Rect.fromLTRB(math.min(from, to), 0, math.max(from, to), g.H),
          Paint()..shader = Gradient.linear(Offset(from, 0), Offset(to, 0), [bank, bank, clear], const [0, .03, 1]));
    }
  }

  /// 수면 그림이 강둑 아래로 더 깔리는 폭(한쪽).
  static const _waterOver = 80.0;

  /// 테마마다 다른 수면 효과.
  void _waterFx(Canvas c, RiverGame g, RiverTheme t, double a) {
    if (a <= 0) return;
    final rw = g.W - 2 * g.bank;
    switch (t.id) {
      case ThemeId.moonlight:
        // 달빛 반사: 화면에 고정된 채 가로 띠마다 엇갈려 일렁입니다.
        // 등불보다 눈에 띄지 않도록 절반 아래 밝기로 은은하게 그립니다.
        final img = art.of(t, 'moon_reflection');
        final w = math.min(160.0, rw * .46);
        final h = w * _aspect(img);
        final cx = g.bank + rw * .62, top = g.H * .13 - h / 2;
        const bands = 7;
        for (var i = 0; i < bands; i++) {
          final sy = img.height * i / bands, sh = img.height / bands;
          final dx = math.sin(g.t * 1.4 + i * 1.3) * 3.5;
          _p.color = _white(a * (.22 + .06 * math.sin(g.t * 1.1 + i * 2.1)));
          c.drawImageRect(img, Rect.fromLTWH(0, sy, img.width.toDouble(), sh),
              Rect.fromLTWH(cx - w / 2 + dx, top + h * i / bands, w, h / bands + .5), _p);
        }
      case ThemeId.hanji:
        // 종이 물결: 강 위에 드문드문 떠서 함께 흘러갑니다.
        final img = art.of(t, 'paper_ripple');
        final period = g.H + 260;
        for (var i = 0; i < 6; i++) {
          final y = (i * period / 6 + g.flow * .96) % period - 130;
          final f = _hash(i * 7 + 3);
          final x = g.bank + 40 + f * math.max(0, rw - 80);
          _sprite(c, img, x, y, 92 + 16 * _hash(i + 11), a: a * (.38 + .12 * math.sin(g.t * .9 + i)), flip: i.isOdd);
        }
      case ThemeId.festival:
        // 강가 불빛 반사: 강둑 가까이 물 위에서 금빛 물비늘이 일렁입니다.
        // (선으로 그리면 남색 수면 위에서 회색으로 탁해져 그림을 씁니다.)
        final img = art.common('fx/reflection');
        final period = g.H + 200;
        for (var i = 0; i < 8; i++) {
          final side = i.isEven ? -1 : 1;
          final y = (i * period / 8 + g.flow) % period - 100;
          final edge = side < 0 ? g.bank + 24 + _hash(i) * 16 : g.W - g.bank - 24 - _hash(i) * 16;
          final s = math.sin(g.t * 2.4 + i * 1.9);
          _sprite(c, img, edge + math.sin(g.t * 1.3 + i) * 2, y, 34 * (1 + .12 * s),
              h: 24, a: a * (.5 + .25 * s), flip: i % 4 > 1, blend: BlendMode.plus);
        }
    }
  }

  static double _hash(int i) {
    final v = math.sin(i * 12.9898 + 78.233) * 43758.5453;
    return v - v.floorToDouble();
  }

  /// 수면의 가로 빛줄기. 흐름보다 조금 느리거나 빠르게 지나가 깊이감을 줍니다.
  void _glints(Canvas c, RiverGame g, Color col) {
    _line.strokeWidth = 1.3;
    for (final s in g.streaks) {
      _line.color = col.withValues(alpha: (s.a * .9).clamp(0, 1).toDouble());
      final w = s.l * .55;
      c.drawLine(Offset(s.x - w / 2, s.y), Offset(s.x + w / 2, s.y), _line);
    }
  }

  /// 배 뒤로 퍼지는 잔물결.
  void _ripples(Canvas c, RiverGame g) {
    final img = art.common('fx/ripple');
    _beginAtlas();
    for (final r in g.rips) {
      _addAtlas(img, r.x, r.y, r.r * 3.4, r.a * .8);
    }
    _flushAtlas(c, img);
  }

  /// 강둑 띠. 실제 강둑 경계에 그림의 빽빽한 부분이 오도록 놓고, 넓은 화면에서는 바깥쪽으로 몇 줄 더 그립니다.
  void _banks(Canvas c, RiverGame g, RiverTheme t, double a) {
    if (a <= 0) return;
    for (final side in const [-1, 1]) {
      final img = art.of(t, side < 0 ? 'bank_left' : 'bank_right');
      final w = img.width * bankArtScale, th = img.height * bankArtScale;
      final x = side < 0 ? g.bank - t.insetL * bankArtScale : g.W - g.bank + t.insetR * bankArtScale - w;
      // 바깥쪽에 화면 가장자리까지 빈 곳이 남으면 띠를 한 줄씩 더 그립니다(바깥 줄은 흐리게).
      // 폰처럼 강둑이 좁으면 띠 바깥은 수면이 비치고, 띠 끝은 그림에서 서서히 투명해집니다.
      var copies = 1;
      while (g.bank > 60 && copies < 6) {
        final last = x + side * w * .75 * (copies - 1);
        if (side < 0 ? last <= 0 : last + w >= g.W) break;
        copies++;
      }
      for (var k = copies - 1; k >= 0; k--) {
        final ox = x + side * w * .75 * k;
        final shift = th * .37 * k;
        _p.color = _white(a * (k == 0 ? 1 : .55));
        for (var y = (g.flow + shift) % th - th; y < g.H; y += th) {
          c.drawImageRect(img, _full(img), Rect.fromLTWH(ox, y, w, th + .5), _p);
        }
      }
    }
  }

  /// 강둑 장식. 강 쪽으로는 [PropSpec.over]만큼만 나오게 놓습니다.
  void _props(Canvas c, RiverGame g) {
    for (final pr in g.props) {
      final t = themes[pr.theme];
      final spec = t.props[pr.spec];
      final img = art.of(t, spec.name);
      final w = spec.width, h = w * _aspect(img);
      final cx = pr.side < 0 ? g.bank + spec.over - w / 2 : g.W - g.bank - spec.over + w / 2;
      final rot = spec.sway == 0 ? 0.0 : math.sin(g.t * 1.1 + pr.phase) * spec.sway * -pr.side;
      _sprite(c, img, cx, pr.y, w, h: h, rot: rot, flip: pr.side > 0, pivot: spec.hang ? -.5 : .5);
    }
  }

  // ---------------------------------------------------------------- 물체

  void _rock(Canvas c, RiverGame g, Obstacle o, RiverTheme t) {
    final img = art.of(t, 'rock');
    final w = o.r * rockDrawK, h = w * _aspect(img);
    final flip = o.shape.isNotEmpty && o.shape.first.$2 > .95;
    // 물살이 부딪히는 위쪽(상류)의 하얀 포말. 천천히 맥박치듯 움직입니다.
    final foam = art.common('fx/foam');
    final pulse = math.sin(g.t * 3 + o.x * .1);
    _sprite(c, foam, o.x, o.y - h * .42 - pulse * .8, w * (1.18 + pulse * .03), a: .55 + .2 * pulse);
    _sprite(c, img, o.x, o.y + 1, w, h: h, flip: flip);
  }

  /// 통나무: 양 끝(나이테 쪽 포함)은 그대로 두고 가운데 껍질 부분만 길이에 맞춰 이어 그립니다.
  /// 가운데 조각은 하나씩 좌우를 뒤집어 붙여 이음새가 보이지 않게 합니다.
  void _log(Canvas c, Image img, Obstacle o) {
    const h = logDrawH;
    final k = h / img.height;
    final top = o.y + o.h / 2 - h / 2;
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    final capL = iw * .09, capR = iw * .25, mid = iw - capL - capR;
    final x0 = o.x - 2, x1 = o.x + o.w + 2;
    final dl = capL * k, dr = capR * k;
    final span = math.max(0.0, x1 - x0 - dl - dr);
    // 가운데 조각 수는 홀수로 맞춥니다. 그래야 마지막 조각이 뒤집히지 않아 오른쪽 끝과 매끄럽게 이어집니다.
    final n = math.max(1, 2 * ((span / (mid * k) - 1) / 2).round() + 1);
    final seg = span / n;
    _p.color = _white(1);
    // 물 위 그림자
    _fill.color = const Color(0x40000000);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x0 + 3, top + 6, x1 - x0, h - 4), const Radius.circular(10)), _fill);
    c.drawImageRect(img, Rect.fromLTWH(0, 0, capL, ih), Rect.fromLTWH(x0, top, dl, h), _p);
    for (var i = 0; i < n; i++) {
      final dx = x0 + dl + seg * i;
      final dst = Rect.fromLTWH(dx - .3, top, seg + .6, h);
      final src = Rect.fromLTWH(capL, 0, mid, ih);
      if (i.isEven) {
        c.drawImageRect(img, src, dst, _p);
      } else {
        c.save();
        c.translate(dst.center.dx, 0);
        c.scale(-1, 1);
        c.drawImageRect(img, src, dst.shift(Offset(-dst.center.dx, 0)), _p);
        c.restore();
      }
    }
    c.drawImageRect(img, Rect.fromLTWH(iw - capR, 0, capR, ih), Rect.fromLTWH(x1 - dr, top, dr, h), _p);
    // 상류 쪽 물살
    _line
      ..strokeWidth = 1.8
      ..color = const Color(0x55DCF0FF);
    c.drawLine(Offset(x0 + 8, top - 2.5), Offset(x1 - 8, top - 2.5), _line);
  }

  void _lanterns(Canvas c, RiverGame g) {
    if (g.lans.isEmpty) return;
    // 빛 번짐: 숨 쉬듯 커졌다 작아집니다. 빛을 더하는 방식(plus)으로 겹친 곳이 더 밝아집니다.
    final glow = art.common('fx/glow');
    _beginAtlas();
    for (final l in g.lans) {
      final b = math.sin(g.t * 2.2 + l.p);
      _addAtlas(glow, l.x, l.y, 84 * (1 + .07 * b), .5 + .16 * b);
    }
    _flushAtlas(c, glow, blend: BlendMode.plus);
    // 물에 비친 빛: 가로로 일렁입니다.
    final refl = art.common('fx/reflection');
    for (final l in g.lans) {
      final s = math.sin(g.t * 3.1 + l.p);
      _sprite(c, refl, l.x, l.y + 19, 30 * (1 + .14 * s), h: 22, a: .55 + .2 * math.sin(g.t * 2.7 + l.p * 1.3));
    }
    for (final l in g.lans) {
      final img = art.of(themes[l.look], 'lantern');
      _sprite(c, img, l.x, l.y + math.sin(g.t * 2 + l.p) * 1.2, lanternDrawH / _aspect(img),
          h: lanternDrawH, rot: math.sin(g.t * 1.6 + l.p) * .05);
    }
  }

  /// 종이배. 레벨별 배(발광 → 물결 → 배 순서로 겹침)를 그리고, 그 그림을 아직 읽지 않았으면 기본 배를 그립니다.
  ///
  /// 기준점 (x, y)에 대한 각 층의 자리(그림 팩 manifest.json, 화면 폭 390 기준 논리 px):
  /// 발광 (−56, −56, 112×96), 물결 (−35, 0, 폭 70), 배 (−28, 12 − 높이, 폭 56). 배 밑이 늘 y + 12에 닿습니다.
  /// 그림 크기는 판정과 상관없습니다(판정 반지름은 game.dart의 boatRadius).
  void _boat(Canvas c, RiverGame g, RiverTheme to, RiverTheme from, double k) {
    final (x, y, tilt, a) = g.boatPose();
    if (a <= 0) return;
    final tier = g.boatTier;
    final blend = k < 1 && from != to;
    if (art.boat(to, tier, 'boat') == null || (blend && art.boat(from, tier, 'boat') == null)) {
      _plainBoat(c, g, x, y, tilt, a, to, from, k);
      return;
    }
    final moving = (g.boatTx - g.boatX).abs().clamp(0.0, 60.0) / 60;
    final fast = (g.speed / 470).clamp(0.0, 1.0);
    final sets = [(to, a), if (blend) (from, a * (1 - k))];

    // 발광: 숨 쉬듯 천천히 밝아졌다 어두워집니다. 배를 따라 조금 기웁니다.
    final breath = math.sin(g.t * 2.1);
    for (final (t, alpha) in sets) {
      final img = art.boat(t, tier, 'glow')!;
      _sprite(c, img, x + tilt * 6, y - 8, 112 * (1 + .035 * breath), h: 96 * (1 + .035 * breath),
          a: alpha * (.82 + .18 * breath));
    }
    // 물결: 빠를수록, 옆으로 움직일수록 길고 진해집니다. 물살에 맞춰 폭이 살짝 출렁입니다.
    final ripple = math.sin(g.t * 5.2);
    for (final (t, alpha) in sets) {
      final img = art.boat(t, tier, 'wake')!;
      final w = 70 * (1 + .12 * fast + .08 * moving + .025 * ripple);
      final h = 70 * _aspect(img) * (1 + .3 * fast + .15 * moving);
      _sprite(c, img, x, y + h / 2, w, h: h, a: alpha * (.7 + .2 * fast + .1 * moving), rot: tilt * .4);
    }
    // 배: 물 위에서 살짝 오르내리고, 움직이는 방향으로 기웁니다. 배 몸통 근처를 중심으로 돕니다.
    final bob = math.sin(g.t * 2.4) * .8;
    for (final (t, alpha) in sets) {
      final img = art.boat(t, tier, 'boat')!;
      final h = boatDrawW * _aspect(img);
      _sprite(c, img, x, y + 12 - h / 2 + bob, boatDrawW, h: h, a: alpha, rot: tilt, pivot: (h / 2 - 8) / h);
    }
    // 별 편지호 장식: 돛 오른쪽 면의 별. 회전 중심은 배 그림과 같은 y + 4.
    if (g.deco.value == decoStar) drawSailStar(c, x, y + 4 + bob, tilt, a, img: _star);
    if (g.deco.value == decoBell) drawBoatBell(c, x, y + 4 + bob, tilt, a, g.bellAng);
    if (g.deco.value == decoRabbit) drawSailRabbit(c, x, y + 4 + bob, tilt, a);
  }

  /// 레벨별 배 그림을 아직 읽지 못했을 때의 기본 배(테마 그림 + 공통 물살·촛불 빛).
  void _plainBoat(Canvas c, RiverGame g, double x, double y, double tilt, double a, RiverTheme to, RiverTheme from,
      double k) {
    // 뱃자국: 빠를수록, 옆으로 움직일수록 진해집니다.
    final wake = art.common('fx/wake');
    final moving = (g.boatTx - g.boatX).abs().clamp(0.0, 60.0) / 60;
    final fast = (g.speed / 470).clamp(0.0, 1.0);
    _sprite(c, wake, x, y + 18, 62 + 14 * fast, a: a * (.25 + .35 * fast + .2 * moving), rot: tilt * .5);
    // 촛불이 물에 비치는 따뜻한 빛. 촛불처럼 불규칙하게 깜빡입니다.
    final flick = .5 + .22 * math.sin(g.t * 11) + .1 * math.sin(g.t * 23 + 1);
    _sprite(c, art.common('fx/glow'), x - 18 * math.cos(tilt), y - 14, 34, a: a * flick, blend: BlendMode.plus);
    void hull(RiverTheme t, double alpha) {
      final img = art.of(t, 'boat');
      final h = boatDrawW * _aspect(img);
      // 그림 아래(배 밑)가 예전 배 몸통 아래(y + 12)에 오도록 놓고, 배 몸통 근처를 중심으로 기울입니다.
      _sprite(c, img, x, y + 12 - h / 2, boatDrawW, h: h, a: alpha, rot: tilt, pivot: (h / 2 - 8) / h);
    }

    hull(to, a);
    if (k < 1 && from != to) hull(from, a * (1 - k));
    if (g.deco.value == decoStar) drawSailStar(c, x, y + 4, tilt, a, img: _star);
    if (g.deco.value == decoBell) drawBoatBell(c, x, y + 4, tilt, a, g.bellAng);
    if (g.deco.value == decoRabbit) drawSailRabbit(c, x, y + 4, tilt, a);
  }

  void _deck(Canvas c, RiverGame g, Deck d) {
    final th = themes[d.look];
    if (th.id == ThemeId.festival) {
      // 가을 축제: 붉은 나무다리 그림. 강폭보다 조금 넓게 걸칩니다.
      final img = art.of(th, 'bridge');
      final w = g.W - 2 * g.bank + 40;
      _sprite(c, img, g.W / 2, d.y + d.h / 2, w);
      // 아치 한가운데의 아래쪽(그림 높이의 약 60%)에 등을 겁니다.
      g.drawBridgeLamp(c, d, Offset(g.W / 2, d.y + d.h / 2 + w * _aspect(img) * .1));
      return;
    }
    drawDeck(c, g.W, d.y, d.h, g.t);
    g.drawBridgeLamp(c, d, Offset(g.W / 2, d.y + d.h - 2));
  }

  void _fireflies(Canvas c, RiverGame g) {
    final img = art.common('fx/firefly');
    _beginAtlas();
    for (final f in g.flies) {
      final a = (.3 + .45 * math.sin(f.p * 3)).clamp(0, 1).toDouble();
      _addAtlas(img, f.x, f.y, 16, a);
    }
    _flushAtlas(c, img, blend: BlendMode.plus);
  }

  // ---------------------------------------------------------------- 연속 배지

  /// 오른쪽 위 연속 수집 판: "연속 7", "점수 ×2", 남은 시간 막대.
  void drawChainBadge(Canvas c, RiverGame g) {
    final key = g.chain * 10 + g.mult;
    if (key != _chainKey) {
      _chainKey = key;
      _chainBig?.dispose();
      _chainSmall?.dispose();
      _chainBig = TextPainter(
        text: TextSpan(
            text: '연속 ${g.chain}',
            style: const TextStyle(fontFamily: 'Jua', fontSize: 19, color: Color(0xFFFFBD4B))),
        textDirection: TextDirection.ltr,
      )..layout();
      _chainSmall = TextPainter(
        text: TextSpan(
            text: g.mult > 1 ? '점수 ×${g.mult}' : '5개면 ×2',
            style: const TextStyle(fontFamily: 'Jua', fontFamilyFallback: ['GowunDodum'], fontSize: 13, color: Color(0xFFFFECC7))),
        textDirection: TextDirection.ltr,
      )..layout();
    }
    final big = _chainBig!, small = _chainSmall!;
    final w = math.max(78.0, math.max(big.width, small.width) + 26);
    final h = big.height + small.height + 20;
    final box = Rect.fromLTWH(g.W - 10 - w, 10, w, h);
    _nine(c, art.of(g.theme, 'combo_panel'), const Rect.fromLTRB(60, 60, 228, 132), box);
    big.paint(c, Offset(box.center.dx - big.width / 2, box.top + 5));
    small.paint(c, Offset(box.center.dx - small.width / 2, box.top + 4 + big.height));
    // 시간 막대: 그림 원본은 실제 크기의 4배입니다.
    final track = art.common('ui/timer_track'), fill = art.common('ui/timer_fill');
    final bar = Rect.fromLTWH(box.left + 12, box.bottom - 9, w - 24, 4);
    _p.color = _white(1);
    c.drawImageRect(track, _full(track), bar, _p);
    final left = (g.chainT / chainWindow).clamp(0.0, 1.0);
    if (left > 0) {
      c.drawImageRect(fill, Rect.fromLTWH(0, 0, fill.width * left, fill.height.toDouble()),
          Rect.fromLTWH(bar.left, bar.top, bar.width * left, bar.height), _p);
    }
  }

  /// 둥근 판 그림을 크기에 맞춰 늘립니다. 판 그림은 실제 크기의 4배로 만들어져 있어 1/4로 줄여 그립니다.
  void _nine(Canvas c, Image img, Rect center, Rect dst) {
    c.save();
    c.translate(dst.left, dst.top);
    c.scale(.25);
    _p.color = _white(1);
    c.drawImageNine(img, center, Rect.fromLTWH(0, 0, dst.width * 4, dst.height * 4), _p);
    c.restore();
  }
}
