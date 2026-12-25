// 강에서 줍는 것: 물수제비 돌과 연잎. 규칙은 game.dart에, 모양은 여기에 있습니다.
//
// 버튼이 없습니다. 배로 지나가면 줍고, 그 자리에서 바로 쓰입니다.
// 모아 두거나 사고파는 일이 없고, 줍지 않아도 손해가 없습니다(docs/game-design.md의 '숙제를 만들지 않기').
import 'dart:math' as math;
import 'dart:ui';

import 'art.dart';
import 'paint.dart';

enum PickupKind {
  /// 주우면 배 앞으로 곧게 튀어 가며 바위와 통나무를 치웁니다.
  stone('물수제비 돌'),

  /// 주우면 배를 감싸 한 번 막아 줍니다.
  leaf('연잎');

  const PickupKind(this.label);
  final String label;
}

/// 첫 번째가 나오는 거리(m)와 그 뒤 간격(m).
const pickupFirst = 60.0, pickupGap = (110.0, 170.0);

/// 줍는 것을 띄우고 그만큼(px) 뒤에 장애물이 옵니다.
const pickupLead = 150.0;

/// 배와 이만큼(px) 가까우면 줍습니다. 등불보다 조금 넉넉합니다.
const pickupReach = 32.0;

/// 물 위에 떠서 내려오는 것.
class Pickup {
  Pickup(this.kind, this.x, this.y);
  final PickupKind kind;
  double x, y;
}

/// 배에서 앞으로 날아가는 돌.
class SkipStone {
  SkipStone(this.x, this.y);
  double x, y;

  /// 지금까지 날아간 거리(px)와 치운 장애물 수.
  double gone = 0;
  int hits = 0;

  /// 화면에서 위로 가는 속도(px/s)와 물에 한 번씩 닿는 간격(px). 약 0.11초마다 '퐁' 소리와 맞습니다.
  static const speed = 640.0, hop = 70.0;

  /// 물 위로 떠오른 높이(px).
  double get lift => 13 * math.sin(math.pi * (gone / hop % 1));
}

/// 돌이 치운 순서에 맞는 소리말.
String skipWord(int hits) => '${'퐁' * math.min(hits, 3)}!';

/// 종이로 접은 납작한 돌. 장애물 바위와 헷갈리지 않게 작고 밝습니다. [w]는 돌의 폭입니다.
/// [art]가 없으면(그림을 읽지 못했으면) 코드로 그립니다.
void drawPebble(Canvas c, Art? art, double x, double y, {double w = 27, double rot = 0}) {
  c.save();
  c.translate(x, y);
  c.rotate(rot);
  if (art != null) {
    final img = art.common('fx/pebble');
    _image(c, img, Rect.fromCenter(center: Offset.zero, width: w, height: w * img.height / img.width));
    c.restore();
    return;
  }
  w *= .78;
  final r = Rect.fromCenter(center: Offset.zero, width: w, height: w * .62);
  c.drawOval(r, Paint()..color = const Color(0xFF8E9AA6));
  c.drawOval(r.deflate(1.4).shift(const Offset(-.6, -1)), Paint()..color = const Color(0xFFC9D3DB));
  c.drawOval(Rect.fromCenter(center: Offset(-w * .14, -w * .13), width: w * .42, height: w * .16),
      Paint()..color = const Color(0xFFF1F6FA));
  c.restore();
}

void _image(Canvas c, Image img, Rect to) => c.drawImageRect(img,
    Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), to, Paint()..filterQuality = FilterQuality.medium);

/// 오목한 연잎 그릇에서 그림이 놓이는 자리. 잎의 반지름을 1로 본 값이고 tool/make_items.py의 자르는 자리와 같습니다.
const _leafBack = Rect.fromLTWH(-.9375, -.8333, 1.875, 1.35), _leafFront = Rect.fromLTWH(-.9, -.4167, 1.8, .9333);

/// 오목한 연잎 그릇. 안쪽과 뒤쪽 벽을 먼저 그리고, 담긴 것을 그린 다음 [front]로 앞쪽 벽을 그립니다.
void drawLeafCup(Canvas c, Art art, double x, double y, double r, {required bool front, double rot = 0}) {
  if (r <= 0) return;
  c.save();
  c.translate(x, y);
  if (!front) {
    // 물에 드리운 그림자
    c.save();
    c.translate(0, r * .36);
    c.scale(1, .34);
    c.drawCircle(
        Offset.zero,
        r,
        Paint()
          ..shader = Gradient.radial(
              Offset.zero, r, [rgba(0, 0, 0, .5), rgba(0, 0, 0, .34), rgba(0, 0, 0, 0)], const [0, .6, 1]));
    c.restore();
  }
  c.rotate(rot);
  c.scale(r);
  _image(c, art.common(front ? 'fx/leaf_front' : 'fx/leaf_back'), front ? _leafFront : _leafBack);
  c.restore();
}

/// 물에 뜬 연잎. 그림을 읽지 못했을 때 코드로 그립니다. 위에서 비스듬히 본 모양이라 납작합니다.
void drawLotusLeaf(Canvas c, double x, double y, double r, double alpha, double t) {
  c.save();
  c.translate(x, y);
  c.scale(1, .6);
  c.rotate(math.sin(t * 1.3) * .07);
  const gap = .16; // 연잎이 갈라진 자리(라디안의 절반)
  const start = -math.pi / 2 + .5;
  Path leaf(double r) {
    final p = Path()..moveTo(0, 0);
    const n = 40;
    for (var i = 0; i <= n; i++) {
      final a = start + gap + (2 * math.pi - 2 * gap) * i / n;
      final q = r * (1 + .035 * math.sin(a * 7));
      p.lineTo(math.cos(a) * q, math.sin(a) * q);
    }
    return p..close();
  }

  c.drawPath(leaf(r).shift(const Offset(3, 6)), Paint()..color = rgba(0, 0, 0, .3 * alpha));
  c.drawPath(
      leaf(r),
      Paint()
        ..shader = Gradient.radial(Offset.zero, r,
            [rgba(126, 178, 112, alpha), rgba(66, 128, 88, alpha), rgba(38, 92, 72, alpha)], const [0, .6, 1]));
  final vein = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 1.1
    ..color = rgba(190, 224, 160, .55 * alpha);
  for (var i = 0; i < 9; i++) {
    final a = start + math.pi / 9 + i * 2 * math.pi / 9;
    c.drawLine(Offset.zero, Offset(math.cos(a), math.sin(a)) * (r * .86), vein);
  }
  c.drawPath(
      leaf(r),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = rgba(184, 226, 160, .8 * alpha));
  c.restore();
}

/// 강에 떠 있는 줍는 것. 주울 수 있다는 뜻으로 은은한 빛과 퍼지는 고리를 함께 그립니다.
void drawPickup(Canvas c, Art? art, Pickup k, double t) {
  final y = k.y + math.sin(t * 2.2) * 1.5;
  final pulse = t * .8 % 1;
  final leaf = k.kind == PickupKind.leaf;
  drawGlow(c, k.x, y, 30, .42 + .1 * math.sin(t * 3));
  c.drawOval(
      Rect.fromCenter(center: Offset(k.x, y + 2), width: 38 + 26 * pulse, height: 24 + 16 * pulse),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = leaf ? rgba(190, 240, 180, .7 * (1 - pulse)) : rgba(214, 236, 255, .7 * (1 - pulse)));
  if (leaf && art != null) {
    drawLeafCup(c, art, k.x, y, 21, front: false);
    drawLeafCup(c, art, k.x, y, 21, front: true);
  } else if (leaf) {
    drawLotusLeaf(c, k.x, y, 17, 1, t);
    // 연잎 위의 이슬
    c.drawCircle(Offset(k.x + 3, y - 1), 2.6, Paint()..color = const Color(0xCCE9F8FF));
  } else {
    drawPebble(c, art, k.x, y);
  }
}

/// 날아가는 돌과 물에 비친 그림자.
void drawSkipStone(Canvas c, Art? art, SkipStone s) {
  c.drawOval(Rect.fromCenter(center: Offset(s.x, s.y + 3), width: 17, height: 7), Paint()..color = rgba(0, 0, 0, .35));
  drawPebble(c, art, s.x, s.y - s.lift, w: 24, rot: s.gone * .02);
}
