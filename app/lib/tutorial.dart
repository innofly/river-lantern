// 첫 실행 튜토리얼: 잔잔한 강에서 끌기 → 등불 모으기 → 바위 피하기를 직접 해 봅니다.
//
// 거리가 늘지 않고 배를 잃지도 않습니다. 점수, 경험치, 편지, 모은 등불 수에도 들어가지 않습니다.
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'game.dart';
import 'paint.dart';

enum LessonStep {
  move('좌우로 끌어 보세요', '배가 손가락을 따라와요.', 2),
  lantern('등불을 모아 보세요', '배가 등불에 닿으면 모을 수 있어요.', 3),
  rock('바위를 피해 보세요', '지금은 부딪혀도 괜찮아요.', 2);

  const LessonStep(this.title, this.note, this.goal);
  final String title, note;

  /// 다음 단계로 넘어가는 데 필요한 횟수.
  final int goal;
}

class Lesson {
  /// 지금 단계와 해낸 횟수. 화면의 안내 글이 이 값을 구독합니다.
  final view = ValueNotifier((step: LessonStep.move, n: 0));

  LessonStep get step => view.value.step;
  int get count => view.value.n;

  /// 모든 단계를 해냈는지.
  bool finished = false;

  /// 1단계: 왼쪽과 오른쪽 자리에 가 봤는지.
  bool left = false, right = false;

  /// 단계를 해낸 뒤 다음 단계까지 쉬는 시간(초). 음수면 진행 중.
  double _rest = -1;

  /// 지금까지 내보낸 등불 수. 좌우를 번갈아 놓는 데 씁니다.
  int _sent = 0;
  double _untilNext = 0;
  Obstacle? _rock;

  static const _leftX = .2, _rightX = .8;

  /// 물 흐르는 속도(px/s). 화면이 길어도 등불이 3.5초쯤 만에 배까지 옵니다.
  double speedFor(RiverGame g) => (g.boatY / 3.5).clamp(140, 280).toDouble();

  /// 한 순간 진행합니다. [v]는 이번에 흐른 거리(px)입니다.
  void tick(RiverGame g, double dt, double v) {
    if (_rest >= 0) {
      _rest -= dt;
      if (_rest < 0) _next();
      return;
    }
    switch (step) {
      case LessonStep.move:
        if (!left && g.boatX <= g.laneX(_leftX + .06)) {
          left = true;
          _did(g);
        } else if (!right && g.boatX >= g.laneX(_rightX - .06)) {
          right = true;
          _did(g);
        }
      case LessonStep.lantern:
        _untilNext -= v;
        // 남은 만큼만 띄웁니다. 놓치면 그만큼 다시 나옵니다.
        if (_untilNext <= 0 && count + g.lans.length < step.goal) {
          g.lans.add(Lantern(g.laneX(const [.25, .75, .5][_sent++ % 3]), -40, 0)..look = g.section.theme.index);
          _untilNext = 210;
        }
      case LessonStep.rock:
        final r = _rock;
        if (r == null) {
          // 배가 있는 자리로 내려보내, 가만히 있으면 부딪히게 합니다.
          final x = g.boatX.clamp(g.laneX(.1), g.laneX(.9)).toDouble();
          g.obs.add(_rock = Obstacle.rock(x, -40, 20, randomRockShape(g.rnd))..look = g.section.theme.index);
        } else if (r.y > g.boatY + 50) {
          _rock = null;
          _did(g);
        }
    }
  }

  void onCollect(RiverGame g) {
    if (step == LessonStep.lantern && _rest < 0) _did(g);
  }

  /// 부딪힌 바위는 사라지고, 잠시 뒤 새 바위가 다시 내려옵니다.
  void onHit() => _rock = null;

  void _did(RiverGame g) {
    view.value = (step: step, n: count + 1);
    if (count >= step.goal) {
      _rest = 1.1;
      g.cheer(const ['좋아요!', '잘했어요!', '완벽해요!'][step.index]);
    } else if (step == LessonStep.move) {
      g.sfx.play('coin0.wav');
    }
  }

  void _next() {
    if (step == LessonStep.values.last) {
      finished = true;
      return;
    }
    view.value = (step: LessonStep.values[step.index + 1], n: 0);
    _untilNext = 0;
  }

  /// 물 위의 안내 그림. 배와 등불, 바위 위에 그립니다.
  void draw(Canvas c, RiverGame g) {
    if (finished) return;
    final pulse = (g.t * .8) % 1;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    switch (step) {
      case LessonStep.move:
        for (final (x, done) in [(_leftX, left), (_rightX, right)]) {
          final p = Offset(g.laneX(x), g.boatY + 4);
          final k = done ? 0.0 : pulse;
          ring.color = done ? rgba(255, 210, 122, .9) : rgba(190, 236, 255, .35 + .5 * (1 - k));
          c.drawOval(Rect.fromCenter(center: p, width: 58 + 16 * k, height: 26 + 7 * k), ring);
          if (done) drawGlow(c, p.dx, p.dy, 26, .5);
        }
        if (_rest < 0) _drawFinger(c, g);
      case LessonStep.lantern:
        for (final l in g.lans) {
          ring.color = rgba(255, 226, 160, .75 * (1 - pulse));
          c.drawCircle(Offset(l.x, l.y), 22 + 16 * pulse, ring);
        }
      case LessonStep.rock:
        final r = _rock;
        if (r == null || r.y > g.boatY) return;
        // 바위 양옆의 화살표: 옆으로 비켜 가라는 뜻입니다. 강둑에 붙은 쪽에는 그리지 않습니다.
        for (final s in const [-1.0, 1.0]) {
          final x = r.x + s * (42 + 8 * pulse);
          if (x + s * 30 < g.bank || x + s * 30 > g.W - g.bank) continue;
          for (var i = 0; i < 2; i++) {
            _chevron(c, x + s * i * 11, r.y, s, rgba(255, 226, 160, .95 - .3 * i - .3 * pulse));
          }
        }
    }
  }

  /// 배 아래에서 좌우로 미끄러지는 손가락 자국과 화살표.
  void _drawFinger(Canvas c, RiverGame g) {
    final y = g.boatY + 74;
    final a = g.laneX(.3), b = g.laneX(.7);
    final x = a + (b - a) * (.5 - .5 * math.cos(g.t * 2.2));
    c.drawLine(
        Offset(a, y),
        Offset(b, y),
        Paint()
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = const Color(0x59FFFFFF));
    _chevron(c, a - 16, y, -1, const Color(0xCCFFFFFF));
    _chevron(c, b + 16, y, 1, const Color(0xCCFFFFFF));
    c.drawCircle(Offset(x, y), 17, Paint()..color = const Color(0x4DFFFFFF));
    c.drawCircle(Offset(x, y), 10, Paint()..color = const Color(0xE6FFFFFF));
  }

  static void _chevron(Canvas c, double x, double y, double dir, Color color) {
    c.drawPath(
        Path()
          ..moveTo(x - dir * 4, y - 8)
          ..lineTo(x + dir * 4, y)
          ..lineTo(x - dir * 4, y + 8),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color);
  }
}
