// 소용돌이 그림: 도는 물살 위로 꽃잎(가을에는 단풍잎)이 휘말려 가운데로 빨려 듭니다.
//
// 끌어당기는 범위와 부딪히는 범위는 game.dart의 whirlPull, whirlCore입니다. 여기서는 모양만 다룹니다.
// 그림 파일은 tool/make_whirl.py가 만듭니다.
import 'dart:math' as math;
import 'dart:ui';

import 'paint.dart';

/// 물살 그림을 그리는 폭(px). 옅어지는 가장자리까지라, 보이는 물살은 끌어당기는 범위와 비슷합니다.
const whirlDrawW = 160.0;

/// 비스듬히 내려다본 납작함.
const whirlSquash = .64;

/// 휘말리는 꽃잎 수와, 바깥에서 가운데까지 빨려 드는 시간(초).
const whirlPetals = 7, _petalTime = 5.2;

/// [i]번째 꽃잎의 자리(소용돌이 가운데에서, 납작하게 누르기 전), 크기, 진하기, 기울기.
/// 안으로 들수록 빨라지고 작아지며, 구멍에 닿기 전에 사라집니다.
({double x, double y, double scale, double alpha, double rot}) whirlPetal(int i, double t) {
  final q = (t / _petalTime + i / whirlPetals) % 1;
  final r = 66 - 54 * math.pow(q, 1.5);
  final a = i * 2.4 + 2 * math.pi * (.4 * q + .75 * q * q * q);
  return (
    x: r * math.cos(a),
    y: r * math.sin(a),
    scale: 1 - .5 * q,
    alpha: math.min(1, math.min(q / .14, (1 - q) / .16)).toDouble(),
    rot: a + 1.2 + math.sin(t * 1.1 + i * 1.9) * .5,
  );
}

/// [swirl]은 도는 물살, [hole]은 돌지 않는 구멍과 빛, [petal]은 꽃잎 한 장입니다.
void drawWhirlArt(Canvas c, Image swirl, Image hole, Image petal, double x, double y, double t) {
  final p = Paint()..filterQuality = FilterQuality.medium;
  void image(Image im, double w, double h) => c.drawImageRect(
      im, Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()), Rect.fromLTWH(-w / 2, -h / 2, w, h), p);

  // 소용돌이마다 조금 다른 때에서 시작해, 나란히 있어도 똑같이 돌지 않습니다.
  t += x * .06;
  c.save();
  c.translate(x, y);
  c.save();
  c.scale(1, whirlSquash);
  c.rotate(t * 1.15 % (2 * math.pi));
  image(swirl, whirlDrawW, whirlDrawW);
  c.restore();
  image(hole, whirlDrawW, whirlDrawW * whirlSquash);
  for (var i = 0; i < whirlPetals; i++) {
    final k = whirlPetal(i, t);
    if (k.alpha <= .01) continue;
    final w = (i.isEven ? 14.5 : 12.0) * k.scale;
    c.save();
    c.translate(k.x, k.y * whirlSquash);
    // 물에 드리운 그림자
    c.drawOval(Rect.fromCenter(center: const Offset(1, 2.5), width: w * .8, height: w * .4),
        Paint()..color = rgba(0, 0, 0, .28 * k.alpha));
    c.scale(1, .8);
    c.rotate(k.rot);
    p.color = Color.fromRGBO(255, 255, 255, k.alpha);
    image(petal, w, w);
    c.restore();
  }
  c.restore();
}
