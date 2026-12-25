// 첫 실행 튜토리얼: 잔잔한 강에서 끌기 → 등불 모으기 → 바위 피하기 → 소용돌이에서 돌아 보기 → 돌과 연잎 줍기를 직접 해 봅니다.
//
// 거리가 늘지 않고 배를 잃지도 않습니다. 점수, 경험치, 편지, 모은 등불 수에도 들어가지 않습니다.
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'game.dart';
import 'items.dart';
import 'paint.dart';

enum LessonStep {
  move('좌우로 끌어 보세요', '배가 손가락을 따라와요.', 2),
  lantern('등불을 모아 보세요', '배가 등불에 닿으면 모을 수 있어요.', 3),
  rock('바위를 피해 보세요', '지금은 부딪혀도 괜찮아요.', 2),
  whirl('소용돌이에 들어가 보세요', '빙빙 돌다가 튕겨 나와요.', 1),
  stone('돌을 주워 보세요', '앞으로 날아가 길을 열어 줘요.', 1),
  leaf('연잎을 주워 보세요', '한 번은 부딪혀도 지켜 줘요.', 2);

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
      case LessonStep.whirl:
        final r = _rock;
        if (r == null) {
          // 배가 있는 자리로 내려보내, 가만히 있으면 강가에서도 빨려 들게 합니다. 피하면 다시 나옵니다.
          g.obs.add(_rock = Obstacle.whirl(g.boatX, -80)..look = g.section.theme.index);
        } else if (g.spin == null && r.y > g.boatY + 90) {
          _rock = null;
        }
      case LessonStep.stone:
        final r = _rock;
        if (r == null && g.pickups.isEmpty && g.stones.isEmpty) {
          // 돌 바로 뒤에 넉넉한 통나무를 둡니다. 어디서 줍든 맞힙니다. 놓치면 둘 다 다시 나옵니다.
          final x = _sendPickup(g, PickupKind.stone);
          _sendLog(g, x - 55, 110, -40 - pickupLead);
        } else if (r != null && r.y > g.boatY + 50) {
          _rock = null;
        }
      case LessonStep.leaf:
        final r = _rock;
        if (r != null && r.y > g.boatY + 50) _rock = null;
        if (!g.leaf && count == 0 && g.pickups.isEmpty) {
          _sendPickup(g, PickupKind.leaf);
        } else if (g.leaf && _rock == null) {
          // 강을 다 막는 통나무라 반드시 부딪히고, 연잎이 막아 주는 것을 보게 됩니다.
          _sendLog(g, g.bank, g.W - 2 * g.bank, -40);
        }
    }
  }

  /// 줍는 것 하나를 좌우 번갈아 띄우고 그 x를 돌려줍니다.
  double _sendPickup(RiverGame g, PickupKind kind) {
    final x = g.laneX(const [.3, .7][_sent++ % 2]);
    g.pickups.add(Pickup(kind, x, -40));
    return x;
  }

  void _sendLog(RiverGame g, double x, double w, double y) =>
      g.obs.add(_rock = Obstacle.log(x, y, w, 20, 0)..look = g.section.theme.index);

  /// 소용돌이에서 튕겨 나와 내려앉았을 때.
  void onSpun(RiverGame g) {
    if (step != LessonStep.whirl || _rest >= 0) return;
    _rock = null;
    _did(g);
  }

  /// 물수제비 돌이 통나무를 치웠을 때.
  void onSkip(RiverGame g) {
    if (step != LessonStep.stone || _rest >= 0) return;
    _rock = null;
    _did(g);
  }

  /// 연잎을 둘렀을 때와 연잎이 막아 주었을 때.
  void onLeaf(RiverGame g) {
    if (step != LessonStep.leaf || _rest >= 0) return;
    _rock = null;
    _did(g);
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
      g.cheer(const ['좋아요!', '잘했어요!', '완벽해요!', '배는 그대로예요!', '시원하네요!', '든든하죠?'][step.index]);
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
      case LessonStep.whirl:
        final r = _rock;
        if (r == null || g.spin != null || r.used || r.y > g.boatY) return;
        // 바위와 반대로, 가운데를 가리키는 화살표: 들어가 보라는 뜻입니다.
        for (final s in const [-1.0, 1.0]) {
          final x = r.x + s * (92 - 8 * pulse);
          if (x + s * 20 < g.bank || x + s * 20 > g.W - g.bank) continue;
          for (var i = 0; i < 2; i++) {
            _chevron(c, x + s * i * 11, r.y, -s, rgba(190, 236, 255, .95 - .3 * i - .3 * pulse));
          }
        }
      case LessonStep.stone:
        // 돌에서 통나무까지 점선: 주우면 저리로 날아간다는 뜻입니다.
        final r = _rock;
        if (r == null || g.pickups.isEmpty) return;
        final k = g.pickups.first;
        for (var y = k.y - 26 - 18 * pulse; y > r.y + r.h + 6; y -= 18) {
          c.drawCircle(Offset(k.x, y), 2.6, Paint()..color = const Color(0xD9FFE2A0));
        }
      case LessonStep.leaf:
        break;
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
