// 소용돌이에 빨려 든 배의 움직임: 가운데로 빙빙 돌아 들어갔다가, 물 위로 튀어 올라 옆에 내려앉습니다.
//
// 언제 빨려 들고 어디에 내려앉을지는 game.dart가 정합니다. 여기서는 그 사이의 자리와 모양만 다룹니다.
import 'dart:math' as math;

import 'whirl.dart' show whirlSquash;

/// 도는 시간(초)과 바퀴 수, 튕겨 나가 내려앉기까지의 시간.
const spinTime = 1.1, spinTurns = 2, tossTime = .5;

/// '동작 줄이기'에서 가운데로 살짝 끌려 드는 시간. 돌지 않습니다.
const stillTime = .35;

/// 가장 작아졌을 때의 크기와, 튀어 오르는 높이(px).
const _least = .62, _hop = 34.0;

/// 도는 원의 반지름(px).
const _orbit = 25.0;

double _smooth(double q) => q * q * (3 - 2 * q);

class Spin {
  /// 배가 소용돌이 가운데에서 ([dx], [dy])만큼 떨어진 곳에서 빨려 듭니다.
  Spin(double dx, double dy, {this.still = false})
      : _a0 = math.atan2(dy / whirlSquash, dx),
        _r0 = math.sqrt(dx * dx + dy * dy / (whirlSquash * whirlSquash));

  final bool still;
  final double _a0, _r0;

  /// 빨려 든 뒤, 튕겨 나간 뒤에 지난 시간(초).
  double time = 0, tossed = 0;

  /// 튕겨 나가기 시작한 자리와 내려앉을 자리.
  double fromX = 0, fromY = 0, toX = 0;
  bool tossing = false;

  bool get wound => time >= (still ? stillTime : spinTime);
  bool get landed => tossing && tossed >= tossTime;

  double get _q => (time / (still ? stillTime : spinTime)).clamp(0, 1).toDouble();
  double get _u => (tossed / tossTime).clamp(0, 1).toDouble();

  /// 지금까지 돈 각도(라디안). 안으로 들수록 빨라집니다.
  double get _turned => still ? 0 : spinTurns * 2 * math.pi * math.pow(_q, 1.35).toDouble();

  void toss(double x, double y, double to) {
    tossing = true;
    fromX = x;
    fromY = y;
    toX = to;
  }

  /// 소용돌이가 ([wx], [wy])에 있을 때 배의 자리. 튀어 오른 높이는 [lift]로 따로 알려 줍니다.
  (double, double) at(double wx, double wy, double boatY) {
    if (tossing) {
      final k = 1 - math.pow(1 - _u, 1.5).toDouble();
      return (fromX + (toX - fromX) * k, fromY + (boatY - fromY) * k);
    }
    final double r;
    if (still) {
      r = _r0 * (1 - .7 * _smooth(_q));
    } else {
      final out = _r0 + (_orbit - _r0) * _smooth(math.min(1, _q / .3));
      r = out * (1 - .8 * _smooth(math.max(0, (_q - .3) / .7)));
    }
    final a = _a0 + _turned;
    return (wx + r * math.cos(a), wy + r * math.sin(a) * whirlSquash);
  }

  double get scale {
    if (still) return 1;
    return tossing ? _least + (1 - _least) * _smooth(math.min(1, _u / .7)) : 1 - (1 - _least) * _smooth(_q);
  }

  /// 배가 도는 모습: 옆모습 그림의 폭을 1 → -1 → 1로 바꿔, 종이배가 제자리에서 돌아 보이게 합니다.
  double get face => still || tossing ? 1 : math.cos(_turned);

  double get lift => still || !tossing ? 0 : _hop * 4 * _u * (1 - _u);

  double get tilt {
    if (still) return 0;
    if (tossing) return (toX - fromX).sign * .3 * math.sin(math.pi * _u);
    return .22 * math.sin(_turned) * _smooth(math.min(1, _q * 3));
  }
}
