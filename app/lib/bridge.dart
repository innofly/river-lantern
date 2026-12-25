// 다리 그림: 달빛 갈대밭과 연꽃 못은 아치가 두 개인 돌다리, 가을 축제는 붉은 나무다리와 나무 기둥입니다.
//
// 부딪히는 자리(기둥 셋)는 game.dart와 level.dart의 '돌다리' 패턴이 정합니다. 여기서는 모양만 그 자리에 맞춥니다.
// 배보다 먼저 [drawBridgeBack](기둥과 물살)을, 배 다음에 [drawBridgeFront](배를 덮는 윗부분)를 그립니다.
// 그림 파일은 tool/make_bridge.py가 만듭니다.
import 'dart:math' as math;
import 'dart:ui';

import 'art.dart';
import 'game.dart' show Deck;
import 'theme.dart';

/// 다리 기둥의 밑동(물에 닿는 곳). [Deck.y]부터의 거리입니다.
const pierBase = 62.0;

/// 돌다리 그림의 위아래 끝([Deck.y] 기준), 폭, 기둥 사이 거리, 양 끝을 잇는 조각의 폭. tool/make_bridge.py와 같습니다.
const _top = -26.0, _bottom = 72.0, _artW = 390.0, _gap = 154.7, _endW = 60.0;

/// 배가 다리에 닿기 전까지 배를 덮는 윗부분의 아래 끝. 그 아래 기둥은 배보다 뒤에 있습니다.
/// 돛 끝이 여기에 닿을 만큼 배가 들어오면 기둥까지 배를 덮습니다. 돛이 가로로 잘려 보이지 않습니다.
const _cover = 40.0, _sail = 47.0;

/// 기둥 그림의 위 끝과 폭. 강가 쪽 기둥은 다리가 낮아져 [_sideTop]부터 그립니다.
const _pierTop = 18.0, _sideTop = 30.0, _pierW = 44.0;

/// 화면 폭에 맞춘 다리의 크기와 자리.
class BridgeSpan {
  BridgeSpan(this.w, double bank)
      : piers = [bank + 13, w / 2, w - bank - 13],
        sx = (w / 2 - bank - 13) / _gap;

  final double w;

  /// 세 기둥의 가운데(왼쪽부터).
  final List<double> piers;

  /// 가로 배율. 세로는 절반만 따라 커져서, 넓은 화면에서도 다리가 강을 너무 덮지 않습니다.
  final double sx;
  double get sy => 1 + (sx - 1) * .5;

  double get pierWidth => 27 * sx;

  /// 돌다리에서 가로 [x] 자리의 아치 아래 끝([Deck.y] 기준).
  double archTop(double x) {
    final c = (x < w / 2 ? piers[0] + piers[1] : piers[1] + piers[2]) / 2;
    final q = (x - c) / ((_gap / 2 - 12.5) * sx);
    return pierBase - 37 * sy * math.sqrt(math.max(0, 1 - q * q));
  }
}

final _p = Paint()..filterQuality = FilterQuality.medium;

/// 돌다리 그림에서 [from]~[to]([Deck.y] 기준, 늘리기 전)만 그립니다. 넓은 화면에서는 양 끝을 화면 가장자리까지 잇습니다.
void _stone(Canvas c, Image img, Image end, BridgeSpan s, double y, double from, double to) {
  double at(double v) => y + pierBase + (v - pierBase) * s.sy;
  final x0 = s.w / 2 - _artW / 2 * s.sx, x1 = s.w - x0;
  Rect src(Image i) {
    final k = i.height / (_bottom - _top);
    return Rect.fromLTRB(0, (from - _top) * k, i.width.toDouble(), (to - _top) * k);
  }

  c.drawImageRect(img, src(img), Rect.fromLTRB(x0, at(from), x1, at(to)), _p);
  final ew = _endW * s.sx;
  for (var x = x0; x > 0; x -= ew) {
    // 0.5px 겹쳐 그려 이음새에 틈이 생기지 않게 합니다. 오른쪽은 왼쪽 조각을 뒤집은 것입니다.
    final dst = Rect.fromLTRB(x - ew, at(from), x + .5, at(to));
    c.drawImageRect(end, src(end), dst, _p);
    c.save();
    c.translate(s.w, 0);
    c.scale(-1, 1);
    c.drawImageRect(end, src(end), dst, _p);
    c.restore();
  }
}

/// 기둥과 밑동의 물살. 배와 등불보다 먼저 그립니다.
void drawBridgeBack(Canvas c, Art art, RiverTheme th, Deck d, BridgeSpan s, double t) {
  if (th.id == ThemeId.festival) {
    final img = art.of(th, 'pier');
    final k = img.height / (_bottom - _pierTop);
    for (var i = 0; i < 3; i++) {
      final top = i == 1 ? _pierTop : _sideTop;
      c.drawImageRect(
          img,
          Rect.fromLTRB(0, (top - _pierTop) * k, img.width.toDouble(), img.height.toDouble()),
          Rect.fromLTRB(s.piers[i] - _pierW / 2, d.y + top, s.piers[i] + _pierW / 2, d.y + _bottom),
          _p);
    }
  } else {
    // 다리 밑 그늘. 배를 덮는 그림과 겹치면 등불과 배까지 어두워지므로 여기서 한 번만 그립니다.
    final top = d.y + 16, bottom = d.y + 56;
    c.drawRect(Rect.fromLTRB(0, top, s.w, bottom),
        Paint()..shader = Gradient.linear(Offset(0, top), Offset(0, bottom), const [Color(0xA6020A12), Color(0x00020A12)]));
    _stone(c, art.of(th, 'stone_bridge'), art.of(th, 'stone_bridge_end'), s, d.y, _top, _bottom);
  }
  final foam = art.common('fx/pier_foam');
  for (final x in s.piers) {
    final w = 52 * (th.id == ThemeId.festival ? 1 : s.sx) * (1 + .04 * math.sin(t * 3 + x));
    c.drawImageRect(foam, Rect.fromLTWH(0, 0, foam.width.toDouble(), foam.height.toDouble()),
        Rect.fromCenter(center: Offset(x, d.y + pierBase + 5 + .5 * math.sin(t * 4 + x)), width: w, height: 14), _p);
  }
}

/// 배를 덮는 윗부분. [boatY]는 배의 세로 위치입니다. 다리 등을 거는 자리(고리)를 돌려줍니다.
Offset drawBridgeFront(Canvas c, Art art, RiverTheme th, Deck d, BridgeSpan s, double boatY) {
  if (th.id == ThemeId.festival) {
    // 붉은 나무다리 그림. 강폭보다 조금 넓게 걸치고, 아치 한가운데의 아래쪽에 등을 겁니다.
    final img = art.of(th, 'bridge');
    final w = s.piers[2] - s.piers[0] + 66, h = w / s.sx * s.sy * img.height / img.width;
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromCenter(center: Offset(s.w / 2, d.y + d.h / 2), width: w, height: h), _p);
    return Offset(s.w / 2, d.y + d.h / 2 + h * .1);
  }
  _stone(c, art.of(th, 'stone_bridge'), art.of(th, 'stone_bridge_end'), s, d.y, _top, boatY + 12 < d.y + _cover + _sail ? pierBase - 1 : _cover);
  // 다리 끝이 강둑에 묻히도록 풀과 꽃으로 덮습니다.
  final (left, right, w) = th.id == ThemeId.moonlight ? ('reeds', 'reeds', 52.0) : ('lotus_peach', 'lotus_coral', 42.0);
  for (final (name, side) in [(left, -1), (right, 1)]) {
    final img = art.of(th, name);
    final h = w * img.height / img.width;
    c.save();
    c.translate(side < 0 ? s.piers[0] - 28 : s.piers[2] + 28, d.y + 76);
    c.scale(side < 0 ? 1 : -1, 1);
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), Rect.fromLTWH(-w / 2, -h, w, h), _p);
    c.restore();
  }
  // 가운데 기둥 위의 돌벽에 등을 겁니다.
  return Offset(s.w / 2, d.y + 6);
}
