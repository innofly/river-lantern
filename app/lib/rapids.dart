// 급류: 장애물 없이 등불만 이어지는 빠른 물살. 규칙은 game.dart에, 값과 모양은 여기에 있습니다.
//
// 피할 것이 없는 쉬어 가는 구간입니다. 등불을 놓쳐도 손해가 없고, 다 모아도 말로만 알려 줍니다.
import 'dart:math' as math;
import 'dart:ui';

import 'paint.dart';

/// 첫 급류가 나올 수 있는 거리(m)와 그 뒤 간격(m).
const rapidsFirst = (150.0, 190.0), rapidsGap = (240.0, 340.0);

/// 빨라지는 배율과, 배가 그 빠르기로 지나가는 시간(초), 등불 수.
const rapidsBoost = 1.6, rapidsSeconds = 4.5, rapidsLanterns = 22;

/// 빨라지고 느려지는 데 걸리는 시간(초).
const rapidsRamp = .5;

/// 물살 끝이 배보다 이만큼(px) 위에 있을 때부터 느려집니다.
const rapidsEase = 200.0;

class Rapids {
  Rapids(this.y, this.length);

  /// 물살이 시작되는 선의 화면 y. 물살은 여기서 위로 [length]만큼 이어집니다.
  double y;
  final double length;
  double get tail => y - length;

  /// 모은 등불 수.
  int got = 0;

  /// 배가 들어왔는지, 다 지나가 모은 수를 알려 주었는지.
  bool entered = false, told = false;

  /// [boatY]에 있는 배가 빠른 물살 안에 있는지.
  bool holds(double boatY) => y > boatY + 20 && tail < boatY - rapidsEase;
}

/// 빠른 물살: 옅은 물빛, 길게 뻗은 물줄기, 들어가는 곳의 물결 무늬.
/// 물 위, 장애물과 등불 아래에 그립니다.
void drawRapids(Canvas c, Rapids r, double left, double right, double h, double t, {bool still = false}) {
  final top = math.max(-20.0, r.tail), bottom = math.min(h + 20, r.y);
  if (bottom <= top) return;
  final w = right - left;
  // 양 끝 120px은 서서히 옅어집니다.
  double fade(double y) => math.min(1, math.min(r.y - y, y - r.tail) / 120).clamp(0, 1).toDouble();
  // 수면 그림이 강둑 아래로도 깔려 있어, 물빛도 그만큼(80px) 넓혀야 강둑 옆에 세로 선이 생기지 않습니다.
  c.drawRect(
      Rect.fromLTRB(left - 80, top, right + 80, bottom),
      Paint()
        ..shader = Gradient.linear(Offset(0, r.tail), Offset(0, r.y), [
          rgba(120, 200, 235, 0),
          rgba(120, 200, 235, .13),
          rgba(120, 200, 235, .13),
          rgba(120, 200, 235, 0),
        ], [0, 120 / r.length, 1 - 120 / r.length, 1]));

  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final foam = Paint();
  const row = 22.0;
  final slide = still ? 0.0 : t * 170;
  final n = (r.length / row).ceil();
  final span = n * row;
  for (var i = 0; i < n; i++) {
    // 줄마다 정해진 자리와 길이. 난수를 쓰지 않아 매번 같은 모양입니다.
    final a = _hash(i * 3), b = _hash(i * 3 + 1), d = _hash(i * 3 + 2);
    final y = r.tail + (i * row + slide * (.7 + .6 * b)) % span;
    final len = 46 + 90 * d;
    if (y - len > bottom || y < top) continue;
    final k = math.min(fade(y), fade(y - len));
    if (k <= 0) continue;
    final x = left + 10 + (w - 20) * a;
    // 양 끝이 뾰족하고 S자로 휜 물줄기. 곧은 선은 비처럼 보입니다.
    final sway = 9 * math.sin(i * 1.7 + (still ? 0 : t * 2.4)), fat = 1.6 + 2.6 * b;
    foam.color = rgba(206, 236, 252, (.1 + .2 * d) * k);
    c.drawPath(
        Path()
          ..moveTo(x, y)
          ..cubicTo(x + sway - fat, y - len * .35, x - sway - fat, y - len * .65, x, y - len)
          ..cubicTo(x - sway + fat, y - len * .65, x + sway + fat, y - len * .35, x, y),
        foam);
  }

  // 들어가는 곳: 앞으로 밀어 준다는 뜻의 물결 세 줄
  for (var i = 0; i < 3; i++) {
    final y = r.y - 14 - i * 20;
    if (y < -30 || y > h + 30) continue;
    final a = still ? .5 : .35 + .3 * math.sin(t * 7 - i * 1.1);
    line
      ..strokeWidth = 3
      ..color = rgba(226, 246, 255, a);
    for (final x in [left + w * .22, left + w * .5, left + w * .78]) {
      c.drawPath(
          Path()
            ..moveTo(x - 22, y + 9)
            ..quadraticBezierTo(x - 5, y + 3, x, y - 5)
            ..quadraticBezierTo(x + 5, y + 3, x + 22, y + 9),
          line);
    }
  }
}

/// 0~1 사이의 고르게 흩어진 값. 웹과 앱에서 같습니다.
double _hash(int i) {
  final v = math.sin(i * 12.9898 + 4.1) * 43758.5453;
  return v - v.floorToDouble();
}
