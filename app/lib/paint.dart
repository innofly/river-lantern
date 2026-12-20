// 게임 그림을 그리는 함수들. 웹 버전(index.html)의 draw* 함수와 같은 모양입니다.
import 'dart:math' as math;
import 'dart:ui';

import 'game.dart' show Reed;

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

void drawMoonShimmer(Canvas c, double w, double h, double t) {
  final mx = w * .62;
  final p = Paint();
  for (var i = 0; i < 14; i++) {
    final y = h * .06 + i * h * .035;
    final ww = (34 - i * 1.8) * (1 + .25 * math.sin(t * 1.3 + i * 1.7));
    p.color = rgba(244, 231, 195, .2 - i * .012);
    c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(mx - ww / 2 + math.sin(t + i) * 4, y, ww, 2.5), const Radius.circular(1.2)), p);
  }
}

void drawBanks(Canvas c, double w, double h, double bank, double flow, double t, List<Reed> reedsL, List<Reed> reedsR) {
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
    c.drawPath(land, Paint()..color = const Color(0xFF0C1D17));
    c.drawPath(
        shore,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = rgba(150, 190, 170, .22));

    final reeds = dir < 0 ? reedsL : reedsR;
    final period = h + 120;
    final rp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final head = Paint()..color = const Color(0xFF5B4330);
    for (final r in reeds) {
      final yy = ((r.y + flow) % period) - 60;
      final base = dir < 0 ? bank - 6 - r.o * .5 : w - bank + 6 + r.o * .5;
      rp.color = r.c < .5 ? const Color(0xFF1F3B2C) : const Color(0xFF2B4A35);
      for (var k = 0; k < r.n; k++) {
        final sw = math.sin(t * 1.6 + r.y + k) * 3;
        final path = Path()
          ..moveTo(base + k * 3 * -dir, yy)
          ..quadraticBezierTo(base + k * 3 * -dir + sw * .5, yy - r.h * .5, base + k * 4 * -dir + sw, yy - r.h);
        c.drawPath(path, rp);
      }
      if (r.c > .8) {
        c.drawOval(Rect.fromCenter(center: Offset(base + math.sin(r.y) * 2, yy - r.h), width: 3.6, height: 8), head);
      }
    }
  }

  side(-1);
  side(1);
}
