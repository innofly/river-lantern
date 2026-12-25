// 게임 그림을 그리는 함수들. 웹 버전(index.html)의 draw* 함수와 같은 모양입니다.
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import 'game.dart' show DecorItem;
import 'level.dart' show Decor;

Color rgba(int r, int g, int b, double a) => Color.fromRGBO(r, g, b, a.clamp(0, 1).toDouble());

/// 등불·배 주위의 따뜻한 빛.
void drawGlow(Canvas c, double x, double y, double radius, double alpha) {
  if (alpha <= 0) return;
  c.drawCircle(
      Offset(x, y),
      radius,
      Paint()
        ..shader = Gradient.radial(Offset(x, y), radius, [
          rgba(255, 200, 110, .75 * alpha),
          rgba(255, 170, 70, .28 * alpha),
          rgba(255, 150, 50, 0),
        ], const [0, .35, 1]));
}

/// 그림 한 장을 (center)에 폭 [w]로, 원본 비율대로 그립니다.
void drawImageCentered(Canvas c, Image img, Offset center, double w, double alpha) {
  final h = w * img.height / img.width;
  drawImageIn(c, img, Rect.fromCenter(center: center, width: w, height: h), alpha);
}

void drawImageIn(Canvas c, Image img, Rect dst, double alpha) {
  if (alpha <= 0) return;
  c.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      dst,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, alpha.clamp(0, 1).toDouble()));
}

/// 바위 윤곽: (각도, 반지름 비율) 9개.
List<(double, double)> randomRockShape(double Function(double, double) rnd) => [
      for (var i = 0; i < 9; i++) (i / 9 * math.pi * 2 + rnd(-.15, .15), rnd(.82, 1.08)),
    ];

Path _rockPath(double x, double y, double r, List<(double, double)> pts, double s, double dx, double dy) {
  final p = Path();
  for (var i = 0; i < pts.length; i++) {
    final (a, f) = pts[i];
    final px = x + dx + math.cos(a) * r * f * s, py = y + dy + math.sin(a) * r * f * s;
    i == 0 ? p.moveTo(px, py) : p.lineTo(px, py);
  }
  return p..close();
}

void drawRock(Canvas c, double x, double y, double r, List<(double, double)> pts, double t, {bool foam = true}) {
  c.drawOval(Rect.fromCenter(center: Offset(x + 5, y + 6), width: r * 2.1, height: r * 1.8),
      Paint()..color = rgba(0, 0, 0, .28));
  c.drawPath(_rockPath(x, y, r, pts, 1, 0, 0), Paint()..color = const Color(0xFF26343E));
  c.drawPath(_rockPath(x, y, r, pts, .68, -r * .16, -r * .2), Paint()..color = const Color(0xFF3D505C));
  c.drawPath(_rockPath(x, y, r, pts, .3, -r * .3, -r * .34), Paint()..color = const Color(0xFF5A707C));
  if (!foam) return;
  final p = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..strokeCap = StrokeCap.round
    ..color = rgba(220, 240, 255, .42);
  final rr = r + 3 + math.sin(t * 6 + x) * 1.2;
  c.drawArc(Rect.fromCircle(center: Offset(x, y), radius: rr), math.pi * 1.12, math.pi * .76, false, p);
  p.color = rgba(220, 240, 255, .18);
  c.drawArc(Rect.fromCircle(center: Offset(x, y), radius: r + 8), math.pi * 1.2, math.pi * .6, false, p);
}

void drawLog(Canvas c, double x, double y, double w, double h) {
  RRect rr(double x, double y, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));
  c.drawRRect(rr(x + 4, y + 6, w, h, 9), Paint()..color = rgba(0, 0, 0, .28));
  c.drawRRect(rr(x, y, w, h, 9), Paint()..color = const Color(0xFF5E3F25));
  c.drawRRect(rr(x + 2, y + 2, w - 6, h * .42, 6), Paint()..color = const Color(0xFF8A6440));
  final line = Paint()
    ..color = const Color(0xFF3F2A17)
    ..strokeWidth = 1.5;
  for (var i = 1; i < 4; i++) {
    final lx = x + w * i / 4;
    c.drawLine(Offset(lx - 10, y + h * .62), Offset(lx + 12, y + h * .62), line);
  }
  final end = Rect.fromCenter(center: Offset(x + w - 5, y + h / 2), width: 12, height: h - 2);
  c.drawOval(end, Paint()..color = const Color(0xFFD1AB75));
  c.drawOval(
      Rect.fromCenter(center: end.center, width: 6, height: h / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFF8A6440));
  c.drawLine(
      Offset(x + 6, y - 4),
      Offset(x + w - 6, y - 4),
      Paint()
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = rgba(220, 240, 255, .38));
}

void drawLantern(Canvas c, double x, double y, double s, double tt) {
  drawGlow(c, x, y, 46 * s, 1);
  c.drawOval(Rect.fromCenter(center: Offset(x, y + 15 * s), width: 24 * s, height: 8 * s),
      Paint()..color = rgba(255, 190, 90, .22));
  final body = Rect.fromCenter(center: Offset(x, y), width: 22 * s, height: 24 * s);
  c.drawOval(
      body,
      Paint()
        ..shader = Gradient.linear(Offset(x - 11 * s, 0), Offset(x + 11 * s, 0),
            const [Color(0xFFFFF0C2), Color(0xFFFFC65E), Color(0xFFE8902C)], const [0, .55, 1]));
  final rib = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = s
    ..color = rgba(180, 90, 20, .45);
  for (final k in const [-5.0, 0.0, 5.0]) {
    final rw = math.max(1.0, (11 - k.abs() * 1.4) * s * .5);
    c.drawOval(Rect.fromCenter(center: Offset(x + k * s * .6, y), width: rw * 2, height: 24 * s), rib);
  }
  final cap = Paint()..color = const Color(0xFFC8372A);
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 7 * s, y - 14 * s, 14 * s, 4 * s), Radius.circular(1.5 * s)), cap);
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 7 * s, y + 10 * s, 14 * s, 4 * s), Radius.circular(1.5 * s)), cap);
  c.drawOval(
      Rect.fromCenter(center: Offset(x - s, y - s + math.sin(tt * 9) * .6 * s), width: 4.4 * s, height: 6.8 * s),
      Paint()..color = const Color(0xFFFFF8E0));
}

Path _poly(List<double> xy) {
  final p = Path()..moveTo(xy[0], xy[1]);
  for (var i = 2; i < xy.length; i += 2) {
    p.lineTo(xy[i], xy[i + 1]);
  }
  return p..close();
}

void drawBoat(Canvas c, double x, double y, double tilt, double alpha, double t) {
  if (alpha <= 0) return;
  c.save();
  if (alpha < 1) c.saveLayer(null, Paint()..color = rgba(0, 0, 0, alpha));
  c.translate(x, y);
  c.rotate(tilt);
  drawGlow(c, 0, -6, 44, 1);
  c.drawOval(Rect.fromCenter(center: const Offset(3, 12), width: 48, height: 12), Paint()..color = rgba(0, 0, 0, .3));
  // 배 몸통 (왼쪽 밝은 면, 오른쪽 그늘 면)
  c.drawPath(_poly([-26, 0, 26, 0, 16, 11, -16, 11]), Paint()..color = const Color(0xFFEFE5D2));
  c.drawPath(_poly([0, 0, 26, 0, 16, 11, 0, 11]), Paint()..color = const Color(0xFFD4C6AB));
  // 돛
  c.drawPath(_poly([0, -26, -15, 0, 0, 0]), Paint()..color = const Color(0xFFFBF6EA));
  c.drawPath(_poly([0, -26, 15, 0, 0, 0]), Paint()..color = const Color(0xFFDDD0B6));
  final fold = Paint()
    ..color = const Color(0xFFB4A487)
    ..strokeWidth = 1.2;
  c.drawLine(const Offset(-26, 0), const Offset(26, 0), fold);
  c.drawLine(const Offset(0, -26), const Offset(0, 11), fold);
  // 초
  c.drawRect(const Rect.fromLTWH(-21, -8, 5, 8), Paint()..color = const Color(0xFFF6F0E4));
  c.drawOval(Rect.fromCenter(center: Offset(-18.5, -11 + math.sin(t * 11) * .5), width: 4.4, height: 7.2),
      Paint()..color = const Color(0xFFFFD27A));
  if (alpha < 1) c.restore();
  c.restore();
}

void drawMoonShimmer(Canvas c, double w, double h, double t, double bank) {
  final mx = bank + (w - 2 * bank) * .62;
  final p = Paint();
  for (var i = 0; i < 14; i++) {
    final y = h * .06 + i * h * .035;
    final ww = (34 - i * 1.8) * (1 + .25 * math.sin(t * 1.3 + i * 1.7));
    p.color = rgba(244, 231, 195, .2 - i * .012);
    c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(mx - ww / 2 + math.sin(t + i) * 4, y, ww, 2.5), const Radius.circular(1.2)), p);
  }
}

void drawBanks(Canvas c, double w, double h, double bank, double flow, double t, List<DecorItem> decorL,
    List<DecorItem> decorR, Color bankColor, Color shoreColor) {
  void side(int dir) {
    double edge(double y) {
      final p = y - flow;
      return bank + math.sin(p * .021 + dir * 2) * 5 + math.sin(p * .067 + dir) * 2.5;
    }

    final land = Path();
    final shore = Path();
    land.moveTo(dir < 0 ? 0 : w, -10);
    for (var y = -10.0; y <= h + 20; y += 14) {
      final ex = dir < 0 ? edge(y) : w - edge(y);
      land.lineTo(ex, y);
      final sx = dir < 0 ? ex + 2 : ex - 2;
      y == -10 ? shore.moveTo(sx, y) : shore.lineTo(sx, y);
    }
    land
      ..lineTo(dir < 0 ? 0 : w, h + 20)
      ..close();
    c.drawPath(land, Paint()..color = bankColor);
    c.drawPath(
        shore,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = shoreColor);

    // 강둑이 넓은 화면(폴드 펼침, 태블릿)에서는 장식을 바깥쪽으로 몇 줄 더 그립니다.
    final rows = bank > 80 ? math.min(4, 1 + ((bank - 40) ~/ 40)) : 1;
    for (var row = 0; row < rows; row++) {
      c.save();
      if (row > 0) c.translate(decorRowShift(dir, row), row * 13.0);
      for (final d in dir < 0 ? decorL : decorR) {
        final base = dir < 0 ? bank - 6 - d.o * .5 : w - bank + 6 + d.o * .5;
        switch (d.style) {
          case Decor.reeds:
            _reeds(c, d, base, dir, t);
          case Decor.pond:
            _pondStems(c, d, base, dir, t);
          case Decor.festival:
            _festival(c, d, base, dir, t, bank);
        }
      }
      c.restore();
    }
  }

  side(-1);
  side(1);
}

/// 강둑 장식을 여러 줄 그릴 때 [row]번째 줄을 옮기는 가로 거리.
/// [dir]은 왼쪽 강둑이 -1, 오른쪽이 1입니다. 강 바깥쪽으로 옮겨야 배와 장애물을 가리지 않습니다.
double decorRowShift(int dir, int row) => dir * row * 38.0;

void _reeds(Canvas c, DecorItem r, double base, int dir, double t) {
  final rp = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round
    ..color = r.c < .5 ? const Color(0xFF1F3B2C) : const Color(0xFF2B4A35);
  for (var k = 0; k < r.n; k++) {
    final sw = math.sin(t * 1.6 + r.y * .1 + k) * 3;
    final path = Path()
      ..moveTo(base + k * 3 * -dir, r.y)
      ..quadraticBezierTo(base + k * 3 * -dir + sw * .5, r.y - r.h * .5, base + k * 4 * -dir + sw, r.y - r.h);
    c.drawPath(path, rp);
  }
  if (r.c > .8) {
    c.drawOval(Rect.fromCenter(center: Offset(base + math.sin(r.o) * 2, r.y - r.h), width: 3.6, height: 8),
        Paint()..color = const Color(0xFF5B4330));
  }
}

/// 연꽃 못(그림 파일이 없을 때): 강 쪽으로 살짝 기운 줄기와 잎.
void _pondStems(Canvas c, DecorItem d, double base, int dir, double t) {
  if (d.c < .35) return; // 듬성듬성
  final sway = math.sin(t * 1.2 + d.o) * 2;
  final len = d.h * 1.6;
  final top = Offset(base + (-dir) * 8 + sway, d.y - len);
  final stalk = Paint()
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round
    ..color = d.c < .7 ? const Color(0xFF2F5A3A) : const Color(0xFF3E6B45);
  c.drawLine(Offset(base, d.y), top, stalk);
  final node = Paint()
    ..strokeWidth = 2
    ..color = const Color(0xFF5C8A5A);
  for (var k = 1; k < 3; k++) {
    final p = Offset.lerp(Offset(base, d.y), top, k / 3)!;
    c.drawLine(p.translate(-2.5, 0), p.translate(2.5, 0), node);
  }
  final leaf = Paint()..color = const Color(0xFF4E7F4C);
  for (var k = 0; k < d.n; k++) {
    c.save();
    c.translate(top.dx, top.dy + k * 5);
    c.rotate((-dir) * (.5 + k * .35) + sway * .05);
    c.drawOval(const Rect.fromLTWH(0, -2, 13, 4), leaf);
    c.restore();
  }
}

/// 가을 축제(그림 파일이 없을 때): 강둑의 작은 집 불빛과 장대에 매단 등.
void _festival(Canvas c, DecorItem d, double base, int dir, double t, double bank) {
  if (d.c < .3) {
    // 집: 지붕과 불 켜진 창문
    final x = dir < 0 ? 4 + d.o * .4 : base + 4 - d.o * .4;
    final house = Rect.fromLTWH(x, d.y - 14, math.min(18, bank - 8), 12);
    c.drawRect(house, Paint()..color = const Color(0xFF2A1E16));
    c.drawPath(
        Path()
          ..moveTo(house.left - 2, house.top)
          ..lineTo(house.center.dx, house.top - 7)
          ..lineTo(house.right + 2, house.top)
          ..close(),
        Paint()..color = const Color(0xFF3A2A1E));
    c.drawRect(Rect.fromCenter(center: house.center.translate(0, 1), width: 4, height: 4),
        Paint()..color = const Color(0xFFFFC65E));
    return;
  }
  if (d.c > .72) return;
  // 장대 등
  final pole = Paint()
    ..strokeWidth = 1.6
    ..color = const Color(0xFF4A3526);
  final topY = d.y - d.h;
  c.drawLine(Offset(base, d.y), Offset(base, topY), pole);
  const colors = [Color(0xFFE5432F), Color(0xFFFFB84D), Color(0xFFFFD27A)];
  final col = colors[(d.o.abs() * 10).floor() % 3];
  final glowA = .55 + .2 * math.sin(t * 2 + d.o);
  drawGlow(c, base, topY + 6, 16, glowA);
  c.drawOval(Rect.fromCenter(center: Offset(base, topY + 6), width: 8, height: 9), Paint()..color = col);
}

/// 소용돌이: 가운데가 어둡고 물결이 빙글빙글 도는 원.
void drawWhirl(Canvas c, double x, double y, double t, {Color line = const Color(0xFFC8E8FF)}) {
  c.drawCircle(
      Offset(x, y),
      58,
      Paint()
        ..shader = Gradient.radial(Offset(x, y), 58,
            [const Color(0xFF041019), const Color(0xAA06202E), const Color(0x0006202E)], const [0, .45, 1]));
  final p = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 4; i++) {
    final r = 14.0 + i * 11;
    final a0 = -t * (3.2 - i * .5) + i * 1.7;
    p
      ..strokeWidth = 2.2 - i * .3
      ..color = line.withValues(alpha: .5 - i * .09);
    c.drawArc(Rect.fromCircle(center: Offset(x, y), radius: r), a0, 2.4, false, p);
    c.drawArc(Rect.fromCircle(center: Offset(x, y), radius: r), a0 + math.pi, 1.6, false, p);
  }
  c.drawCircle(Offset(x, y), 7, Paint()..color = const Color(0xFF020A10));
}

/// 다리 기둥: 물 위로 보이는 돌기둥과 물살.
void drawPillar(Canvas c, double x, double y, double w, double h, double t, {Color stone = const Color(0xFF6B6974)}) {
  c.drawRect(Rect.fromLTWH(x + 4, y + 6, w, h), Paint()..color = rgba(0, 0, 0, .3));
  c.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = Color.lerp(stone, const Color(0xFF000000), .26)!);
  c.drawRect(Rect.fromLTWH(x, y, w * .45, h), Paint()..color = stone);
  final line = Paint()
    ..strokeWidth = 1
    ..color = Color.lerp(stone, const Color(0xFF000000), .45)!;
  for (var k = 1; k < 4; k++) {
    c.drawLine(Offset(x, y + h * k / 4), Offset(x + w, y + h * k / 4), line);
  }
  final foam = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round
    ..color = rgba(220, 240, 255, .4);
  c.drawLine(Offset(x - 3, y - 3 + math.sin(t * 6 + x) * 1), Offset(x + w + 3, y - 3), foam);
}

/// 돌다리 상판. 배가 그 아래로 지나갑니다.
void drawDeck(Canvas c, double w, double y, double h, double t) {
  c.drawRect(Rect.fromLTWH(0, y + h, w, 10), Paint()..color = rgba(0, 0, 0, .28));
  c.drawRect(Rect.fromLTWH(0, y, w, h), Paint()..color = const Color(0xF0605E69));
  c.drawRect(Rect.fromLTWH(0, y, w, 6), Paint()..color = const Color(0xFF85838F));
  c.drawRect(Rect.fromLTWH(0, y + h - 5, w, 5), Paint()..color = const Color(0xFF45434C));
  // 난간 기둥과 매달린 등
  final post = Paint()..color = const Color(0xFF8E8C98);
  const colors = [Color(0xFFE5432F), Color(0xFFFFB84D)];
  var i = 0;
  for (var x = 14.0; x < w; x += 34, i++) {
    c.drawRect(Rect.fromLTWH(x - 2, y + 2, 4, 8), post);
    if (i.isOdd) {
      drawGlow(c, x + 17, y + h * .6, 14, .5 + .15 * math.sin(t * 2 + x));
      c.drawOval(Rect.fromCenter(center: Offset(x + 17, y + h * .6), width: 8, height: 9),
          Paint()..color = colors[(i ~/ 2) % 2]);
    }
  }
}

/// 연속 수집 배지: 오른쪽 위에 "연속 7 · 점수 ×2"와 남은 시간 막대.
void drawChainBadge(Canvas c, double w, int chain, int mult, double left) {
  final big = TextPainter(
    text: TextSpan(text: '연속 $chain', style: const TextStyle(fontFamily: 'Jua', fontSize: 20, color: Color(0xFFFFB84D))),
    textDirection: TextDirection.ltr,
  )..layout();
  final small = TextPainter(
    text: TextSpan(
        text: mult > 1 ? '점수 ×$mult' : '5개면 ×2',
        style: const TextStyle(fontFamily: 'Jua', fontFamilyFallback: ['GowunDodum'], fontSize: 13, color: Color(0xFFCFDBE3))),
    textDirection: TextDirection.ltr,
  )..layout();
  final bw = math.max(big.width, small.width) + 20;
  final box = Rect.fromLTWH(w - 12 - bw, 10, bw, big.height + small.height + 16);
  c.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(12)), Paint()..color = const Color(0xB306121B));
  big.paint(c, Offset(box.center.dx - big.width / 2, box.top + 5));
  small.paint(c, Offset(box.center.dx - small.width / 2, box.top + 5 + big.height));
  big.dispose();
  small.dispose();
  final bar = Rect.fromLTWH(box.left + 8, box.bottom - 6, (bw - 16) * left.clamp(0, 1), 3);
  c.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(2)), Paint()..color = const Color(0xFFFFB84D));
}


// ---------------------------------------------------------------- 첫 편지

/// 다섯 꼭짓점 별. [r]은 바깥 반지름.
Path starPath(double x, double y, double r, {double rot = 0, double inner = .45}) {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + rot + i * math.pi / 5;
    final rr = i.isEven ? r : r * inner;
    final o = Offset(x + math.cos(a) * rr, y + math.sin(a) * rr);
    i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
  }
  return p..close();
}

void drawStar(Canvas c, double x, double y, double r, Color color, {double rot = 0}) {
  c.drawPath(starPath(x, y, r, rot: rot), Paint()..color = color);
}

/// 별 편지호 장식: 돛 한쪽에 손으로 그린 별. 배와 함께 기울도록 회전 중심([px], [py]) 기준으로 놓습니다.
/// [img]가 있으면 그 그림(star.png)을 쓰고, 없으면 코드로 그립니다.
void drawSailStar(Canvas c, double px, double py, double tilt, double alpha,
    {double sailX = 5, double sailY = -17, double r = 5.2, Image? img}) {
  if (alpha <= 0) return;
  c.save();
  c.translate(px, py);
  c.rotate(tilt);
  if (img != null) {
    // 그림 속 별은 캔버스 폭의 약 92%입니다. 꼭짓점 사이 폭이 코드 별(2r)보다 조금 크게 보이도록 2.6r로 그립니다.
    c.translate(sailX, sailY);
    c.rotate(-.12);
    drawImageCentered(c, img, Offset.zero, r * 2.6, alpha);
    c.restore();
    return;
  }
  final p = starPath(sailX, sailY, r, rot: -.12, inner: .5);
  c.drawPath(p, Paint()..color = rgba(255, 226, 150, .95 * alpha));
  c.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9
        ..strokeJoin = StrokeJoin.round
        ..color = rgba(176, 120, 40, .8 * alpha));
  c.restore();
}

/// 별 창문 집(강둑 위의 작은 기와집 실루엣). (x, y)는 창문 한가운데.
/// [glow]가 0이면 꺼진 창, 1이면 별이 달린 밝은 창입니다(깜박일 때 1보다 커질 수 있음).
void drawStarHouse(Canvas c, double x, double y, double glow, double t, {double scale = 1}) {
  if (scale != 1) {
    c.save();
    c.translate(x, y);
    c.scale(scale);
    c.translate(-x, -y);
    drawStarHouse(c, x, y, glow, t);
    c.restore();
    return;
  }
  final g = glow.clamp(0, 1.3).toDouble();
  if (g > 0) drawGlow(c, x, y + 2, 30 + 12 * g, .75 * math.min(1, g));
  // 기단과 벽
  c.drawRect(Rect.fromLTRB(x - 20, y + 13, x + 20, y + 18), Paint()..color = const Color(0xFF161C26));
  c.drawRect(Rect.fromLTRB(x - 17, y - 10, x + 17, y + 14), Paint()..color = const Color(0xFF243042));
  final post = Paint()..color = const Color(0xFF1A2330);
  for (final dx in [-17.0, 14.0]) {
    c.drawRect(Rect.fromLTWH(x + dx, y - 10, 3, 24), post);
  }
  // 처마가 살짝 들린 지붕
  final roof = Path()
    ..moveTo(x - 28, y - 7)
    ..quadraticBezierTo(x - 20, y - 11, x - 14, y - 22)
    ..lineTo(x + 14, y - 22)
    ..quadraticBezierTo(x + 20, y - 11, x + 28, y - 7)
    ..quadraticBezierTo(x, y - 12, x - 28, y - 7)
    ..close();
  c.drawPath(roof, Paint()..color = const Color(0xFF131A25));
  c.drawLine(Offset(x - 14, y - 22), Offset(x + 14, y - 22),
      Paint()
        ..color = const Color(0x66BFD8EE)
        ..strokeWidth = 1.2);
  // 창
  final win = Rect.fromCenter(center: Offset(x, y + 1), width: 13, height: 13);
  c.drawRect(win, Paint()..color = Color.lerp(const Color(0xFF0D1520), const Color(0xFFFFD27A), math.min(1, g))!);
  if (g > 0) drawStar(c, x, y + 1, 5.2 * math.min(1, g), rgba(255, 248, 220, math.min(1, g)));
  final lattice = Paint()
    ..color = const Color(0xFF3A4658)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1;
  c.drawRect(win, lattice);
  // 집 앞 갈대 몇 줄기
  final reed = Paint()
    ..color = const Color(0xFF2E3D30)
    ..strokeWidth = 1.4
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 5; i++) {
    final bx = x - 22 + i * 10.0, sway = math.sin(t * 1.3 + i) * 2;
    c.drawLine(Offset(bx, y + 22), Offset(bx + sway, y + 6 - (i % 2) * 5), reed);
  }
}

// ---------- 두 번째 편지: 풍경과 방울 ----------

/// 작은 놋쇠 방울. (x, y)는 매단 끈의 위쪽 끝이고, [rot]만큼 흔들립니다(0이면 똑바로 아래).
/// [fish]가 있으면 풍경처럼 방울 아래에 물고기 모양 바람판을 답니다.
void drawHangingBell(Canvas c, double x, double y, double rot, double alpha,
    {double r = 5, bool fish = false, double glow = 0}) {
  if (alpha <= 0) return;
  c.save();
  c.translate(x, y);
  c.rotate(rot);
  final line = Paint()
    ..strokeWidth = math.max(.8, r * .14)
    ..color = rgba(120, 90, 60, .9 * alpha);
  final top = r * .7;
  c.drawLine(Offset.zero, Offset(0, top), line);
  if (glow > 0) drawGlow(c, 0, top + r * 1.1, r * 4.2, glow);
  // 몸통: 위는 좁고 아래 테두리가 벌어진 종 모양.
  final b = Path()
    ..moveTo(-r * .5, top + r * .15)
    ..quadraticBezierTo(-r * .62, top + r * 1.25, -r, top + r * 1.75)
    ..lineTo(r, top + r * 1.75)
    ..quadraticBezierTo(r * .62, top + r * 1.25, r * .5, top + r * .15)
    ..quadraticBezierTo(0, top - r * .2, -r * .5, top + r * .15)
    ..close();
  c.drawPath(
      b,
      Paint()
        ..shader = Gradient.linear(Offset(-r, 0), Offset(r, 0), [
          rgba(150, 102, 48, alpha),
          rgba(236, 196, 120, alpha),
          rgba(126, 82, 38, alpha),
        ], const [0, .42, 1]));
  // 아래 테두리와 꼭지.
  c.drawLine(Offset(-r, top + r * 1.75), Offset(r, top + r * 1.75),
      Paint()
        ..strokeWidth = math.max(1, r * .22)
        ..strokeCap = StrokeCap.round
        ..color = rgba(110, 70, 30, alpha));
  c.drawCircle(Offset(0, top - r * .05), r * .2, Paint()..color = rgba(170, 120, 60, alpha));
  if (fish) {
    // 풍경 바람판: 끈 아래에 매달린 작은 물고기(머리가 위).
    final fy = top + r * 1.75;
    c.drawLine(Offset(0, fy), Offset(0, fy + r * 1.1), line);
    final fc = rgba(126, 178, 160, alpha);
    final cy = fy + r * 1.1 + r * .9;
    c.drawOval(Rect.fromCenter(center: Offset(0, cy), width: r * .9, height: r * 1.8), Paint()..color = fc);
    c.drawPath(
        Path()
          ..moveTo(0, cy + r * .7)
          ..lineTo(-r * .55, cy + r * 1.45)
          ..lineTo(r * .55, cy + r * 1.45)
          ..close(),
        Paint()..color = fc);
    c.drawCircle(Offset(-r * .15, cy - r * .45), r * .1, Paint()..color = rgba(40, 60, 60, alpha));
  }
  c.restore();
}

/// 풍경 달린 배 장식: 뱃머리 쪽 작은 막대 끝에 매단 방울. [ang]은 화면 기준 흔들림 각도입니다.
/// 배와 함께 기울도록 회전 중심([px], [py]) 기준으로 놓습니다.
void drawBoatBell(Canvas c, double px, double py, double tilt, double alpha, double ang) {
  if (alpha <= 0) return;
  c.save();
  c.translate(px, py);
  c.rotate(tilt);
  const tip = Offset(23, -9);
  c.drawLine(const Offset(18, 2), tip,
      Paint()
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round
        ..color = rgba(150, 112, 70, alpha));
  // 방울은 배가 기울어도 아래를 향하고, 흔들림만큼 더 돕니다.
  drawHangingBell(c, tip.dx, tip.dy, ang - tilt, alpha, r: 3.4);
  c.restore();
}

// ---------- 세 번째 편지: 달과 토끼 ----------

/// 달 토끼 옆모습(앉아서 왼쪽을 봄). 반지름 1인 원 안에 들어갑니다.
Path _rabbit() {
  var p = Path();
  // (가운데 x, y, 폭, 높이, 기울기)
  for (final (x, y, w, h, rot) in const [
    (.16, .34, .98, .74, .0), // 몸통
    (-.3, -.08, .56, .48, .0), // 머리
    (-.2, -.55, .19, .62, .12), // 앞 귀
    (.06, -.5, .19, .6, .5), // 뒤 귀
    (.68, .4, .26, .24, .0), // 꼬리
    (-.24, .6, .4, .2, .0), // 앞발
    (.36, .62, .56, .22, .0), // 뒷발
  ]) {
    // 기울어진 타원을 다각형으로 만듭니다.
    final o = Path()
      ..addPolygon([
        for (var i = 0; i < 28; i++)
          () {
            final a = i * math.pi / 14, u = math.cos(a) * w / 2, v = math.sin(a) * h / 2;
            return Offset(x + u * math.cos(rot) - v * math.sin(rot), y + u * math.sin(rot) + v * math.cos(rot));
          }(),
      ], true);
    p = Path.combine(PathOperation.union, p, o);
  }
  return p;
}

/// 초승달. 반지름 1인 원 안에 들어갑니다.
Path _crescent() => Path.combine(
    PathOperation.difference,
    Path()..addOval(Rect.fromCircle(center: const Offset(-.06, 0), radius: .8)),
    Path()..addOval(Rect.fromCircle(center: const Offset(.32, -.16), radius: .66)));

// 모양은 한 번만 만들어 두고, 그릴 때는 크기만 바꿉니다.
final _rabbitShape = _rabbit(), _crescentShape = _crescent();

/// 물 위에 뜬 문양: 빛나는 둥근 종이에 달 또는 토끼. [pulse](0~1)는 밖으로 퍼지는 고리입니다.
void drawLampMark(Canvas c, double x, double y, double r, int art, double alpha, {double pulse = 0}) {
  if (alpha <= 0) return;
  drawGlow(c, x, y, r * 2, .5 * alpha);
  c.drawCircle(
      Offset(x, y),
      r + 12 * pulse,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = rgba(255, 232, 176, .6 * (1 - pulse) * alpha));
  drawLampDisc(c, x, y, r, art, alpha);
}

/// 둥근 종이등의 앞면: 밝은 한지에 그림 하나.
void drawLampDisc(Canvas c, double x, double y, double r, int art, double alpha) {
  c.drawCircle(
      Offset(x, y),
      r,
      Paint()
        ..shader = Gradient.radial(Offset(x, y), r, [
          rgba(255, 244, 208, alpha),
          rgba(255, 214, 132, alpha),
        ], const [.3, 1]));
  c.drawCircle(
      Offset(x, y),
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(.8, r * .09)
        ..color = rgba(164, 88, 40, alpha));
  c.save();
  c.translate(x, y);
  c.scale(r * .76);
  c.drawPath(art == 1 ? _crescentShape : _rabbitShape,
      Paint()..color = art == 1 ? rgba(206, 112, 34, alpha) : rgba(122, 66, 50, alpha));
  c.restore();
}

/// 어두운 바탕에서 아직 모으지 않은 등: 테두리와 그림만 옅게.
void drawLampOutline(Canvas c, double x, double y, double r, int art) {
  const col = Color(0xA6FFE2A8);
  c.drawCircle(
      Offset(x, y),
      r - .7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = col);
  c.save();
  c.translate(x, y);
  c.scale(r * .72);
  c.drawPath(art == 1 ? _crescentShape : _rabbitShape, Paint()..color = col);
  c.restore();
}

/// 다리 아래 고리에 매단 등. (x, y)는 고리 위치. [art]가 0이면 빈 고리만 보입니다.
void drawHangingLamp(Canvas c, double x, double y, int art, double swing, {double scale = 1, double r = 12}) {
  final metal = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..color = const Color(0xFFE0B070);
  c.save();
  c.translate(x, y);
  c.rotate(swing);
  c.drawLine(Offset.zero, const Offset(0, 5), metal);
  if (art == 0) {
    // 빈자리: 고리와, 등이 걸릴 자리를 알려 주는 점선 원.
    c.drawCircle(const Offset(0, 7.5), 2.5, metal);
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0x99FFE2A8);
    for (var i = 0; i < 8; i++) {
      c.drawArc(Rect.fromCircle(center: Offset(0, 10 + r), radius: r), i * math.pi / 4, math.pi / 7, false, dash);
    }
  } else {
    c.translate(0, 5);
    c.scale(scale);
    drawGlow(c, 0, r + 1, r * 2.6, .75);
    final cap = Paint()..color = const Color(0xFF8E3A26);
    drawLampDisc(c, 0, r + 1, r, art, 1);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(0, 1), width: r * .9, height: 3.4), const Radius.circular(1.5)), cap);
    c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, r * 2 + 1), width: r * .8, height: 3), const Radius.circular(1.5)), cap);
    c.drawLine(Offset(0, r * 2 + 2), Offset(0, r * 2 + 8), Paint()
      ..strokeWidth = 1.6
      ..color = const Color(0xFFC8483A));
  }
  c.restore();
}

/// 달토끼배 장식: 돛에 그린 둥근 달과 토끼. 배와 함께 기울도록 회전 중심 기준으로 놓습니다.
void drawSailRabbit(Canvas c, double px, double py, double tilt, double alpha,
    {double sailX = 5, double sailY = -17, double r = 6.4}) {
  if (alpha <= 0) return;
  c.save();
  c.translate(px, py);
  c.rotate(tilt);
  drawLampDisc(c, sailX, sailY, r, 2, alpha);
  c.restore();
}

/// 연꽃 못 어귀의 처마 끝과 풍경. (hx, hy)는 처마 끝(풍경을 매단 곳), [w]는 화면 폭(처마는 오른쪽 끝에서 나옵니다).
/// [lit]이면 소리를 되찾은 풍경이라 은은하게 빛납니다.
void drawChimeEave(Canvas c, double hx, double hy, double w, double swing, bool lit) {
  // 처마: 오른쪽 강둑에서 강 쪽으로 뻗고 끝이 살짝 들린 기와 지붕 모서리.
  final roof = Path()
    ..moveTo(w + 6, hy - 40)
    ..quadraticBezierTo(hx + 30, hy - 30, hx - 6, hy - 10)
    ..quadraticBezierTo(hx - 2, hy - 2, hx + 6, hy - 4)
    ..quadraticBezierTo(hx + 34, hy - 14, w + 6, hy - 18)
    ..close();
  c.drawPath(roof, Paint()..color = const Color(0xFF26303C));
  c.drawPath(
      Path()
        ..moveTo(hx - 6, hy - 10)
        ..quadraticBezierTo(hx + 30, hy - 30, w + 6, hy - 40),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFF8B9AAE));
  // 서까래 끝(처마 아래 동그란 나무 끝).
  final wood = Paint()..color = const Color(0xFF9C7448);
  for (var i = 0; i < 4; i++) {
    final x = hx + 14 + i * 13.0;
    if (x > w) break;
    c.drawCircle(Offset(x, hy - 9 - i * 2.6), 2.4, wood);
  }
  drawHangingBell(c, hx, hy - 4, swing, lit ? 1 : .85, r: 7, fish: true, glow: lit ? .35 : 0);
}
