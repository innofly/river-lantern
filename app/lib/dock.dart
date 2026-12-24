// 출발 나루의 성장과 후일담 편지.
//
// 나루는 지금까지 모은 등불 수(Store.lanterns)에 따라 자랍니다. 지금은 1단계 '등불길'까지 있습니다.
// 후일담은 세 번째 편지의 엽서까지 본 뒤에 옵니다. 엽서보다 먼저 오면 아이의 이야기 순서가 뒤바뀝니다.
import 'dart:math' as math;
import 'dart:ui';

import 'paint.dart';

/// 등불길이 생기는 누적 등불 수.
const dockLightsAt = 100;

/// 나루 등대의 수와 자리(m). 짝수 번째는 왼쪽, 홀수 번째는 오른쪽 강둑입니다.
const dockPosts = 12;
double dockPostMeters(int i) => 1.0 + i * 1.7;

/// 처음 켜지는 판에서 배가 이만큼(m) 앞에 다가가면 불이 들어옵니다.
const dockLightAhead = 8.0;

/// 후일담 편지.
class AfterStory {
  const AfterStory({required this.title, required this.from, required this.body, required this.go});
  final String title, from, body, go;
}

/// 첫 후일담: 첫 편지에서 엄마를 기다리던 아이가 엄마 배에 탑니다.
/// 첫 편지의 "강에서 보면 옆집이랑 똑같아요"와 답장의 "뿌뿌, 두 번"을 되돌려 줍니다.
const nightBoatStory = AfterStory(
  title: '밤배에서 본 별',
  from: '갈대밭 끝집 아이',
  body: '뱃사공님, 저 기억하세요?\n'
      '창에 별을 달아 주신 갈대밭 끝집이에요.\n'
      '오늘은 엄마 배에 같이 탔어요.\n'
      '강에서 보니까 우리 집이 어딘지 바로 알겠던걸요.\n'
      '그래서 이번엔 제가 울렸어요.\n'
      '뿌뿌, 두 번이요.',
  go: '밤배를 만나러 출발',
);

/// 후일담의 상태(Store.news).
const newsNone = 0, newsArrived = 1, newsRead = 2, newsMet = 3;

/// 강둑의 나무 등대. (x, y)는 기둥 밑이고 [side]는 강이 있는 쪽(1이면 오른쪽)입니다.
/// [lit]은 불빛(0~1)입니다. 0이면 등이 걸리지 않은 빈 기둥입니다.
/// 모으는 등불과 헷갈리지 않게 작게, 강둑 위에 매달아 그립니다.
void drawDockPost(Canvas c, double x, double y, double side, double lit, double t, {Image? lantern}) {
  const h = 44.0;
  final wood = Paint()
    ..color = const Color(0xFF6A5548)
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  final edge = Paint()
    ..color = const Color(0x66C9B79A)
    ..strokeWidth = 1;
  c.drawOval(Rect.fromCenter(center: Offset(x, y + 1), width: 14, height: 5), Paint()..color = const Color(0x59000000));
  c.drawLine(Offset(x, y), Offset(x, y - h), wood);
  c.drawLine(Offset(x, y - h + 3), Offset(x + side * 12, y - h), wood..strokeWidth = 2.4);
  c.drawLine(Offset(x + side, y - 2), Offset(x + side, y - h + 4), edge);
  if (lit <= 0) return;
  final k = lit.clamp(0, 1).toDouble();
  final lx = x + side * 11, ly = y - h + 13 + math.sin(t * 1.7 + x + y * .01) * .4;
  final breathe = .85 + .15 * math.sin(t * 2.3 + x * .3 + side);
  // 물과 풀에 번지는 빛
  drawGlow(c, lx + side * 8, y + 2, 30, .3 * k * breathe);
  drawGlow(c, lx, ly, 26, .75 * k * breathe);
  if (lantern != null) {
    const lh = 22.0;
    drawImageCentered(c, lantern, Offset(lx, ly), lh * lantern.width / lantern.height, k);
  } else {
    drawLantern(c, lx, ly, .6 * (.6 + .4 * k), t);
  }
}

/// 왼쪽 강둑에서 강으로 조금 나온 나무 나루터. (x, y)는 강둑 경계의 가운데입니다.
void drawJetty(Canvas c, double x, double y) {
  c.drawRect(Rect.fromLTRB(x - 40, y - 8, x + 17, y + 16), Paint()..color = const Color(0x4D000000));
  final line = Paint()
    ..color = const Color(0xFF33271F)
    ..strokeWidth = 1.2;
  for (var i = 0; i < 6; i++) {
    final r = Rect.fromLTWH(x - 42 + i * 9.6, y - 12, 9.6, 24);
    c.drawRect(r, Paint()..color = i.isEven ? const Color(0xFF6B5443) : const Color(0xFF5E493A));
    c.drawLine(r.topRight, r.bottomRight, line);
  }
  for (final dy in const [-12.0, 12.0]) {
    c.drawCircle(Offset(x + 13, y + dy), 3.6, Paint()..color = const Color(0xFF3D2F27));
    c.drawCircle(Offset(x + 13, y + dy - .8), 2.4, Paint()..color = const Color(0xFF8A6F59));
  }
}

/// 엄마와 아이가 탄 밤배. (x, y)는 배 몸통의 가운데입니다.
/// [horn]은 뱃고동이 울리기 시작한 뒤 지난 시간(초). 음수면 조용합니다. 소리를 꺼도 알 수 있게 두 번 물결 모양이 퍼집니다.
void drawNightBoat(Canvas c, double x, double y, double t, {double horn = -1}) {
  c.save();
  c.translate(x, y + math.sin(t * 2) * 1.2);
  c.rotate(math.sin(t * 1.4) * .025);
  drawGlow(c, 31, -27, 44, .8);
  // 물결과 그림자
  c.drawOval(const Rect.fromLTWH(-38, 7, 76, 13), Paint()..color = const Color(0x4D000000));
  final wave = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.3
    ..color = const Color(0x80CFE6F5);
  c.drawArc(const Rect.fromLTWH(-43, 3, 86, 18), .25, math.pi - .5, false, wave);

  // 엄마: 뒤쪽에 서서 노를 잡고 있습니다.
  c.drawLine(
      const Offset(-26, -34),
      const Offset(-37, 14),
      Paint()
        ..color = const Color(0xFF8A6F59)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round);
  _figure(c, -14, 0, 28, const Color(0xFF3F6C8C), const Color(0xFFE9E2D2));
  final arm = Paint()
    ..color = const Color(0xFF356080)
    ..strokeWidth = 3.4
    ..strokeCap = StrokeCap.round;
  c.drawLine(const Offset(-17, -17), const Offset(-28, -21), arm);

  // 아이: 앞쪽에서 손을 흔듭니다. 엽서의 아이와 같은 주황빛 옷입니다.
  _figure(c, 6, 0, 19, const Color(0xFFD98A5A), const Color(0xFFF2D7A0));
  final wag = math.sin(t * 7) * 2.5;
  c.drawLine(
      const Offset(8, -11),
      Offset(14 + wag, -22),
      arm
        ..color = const Color(0xFFC57848)
        ..strokeWidth = 3);
  c.drawCircle(Offset(14 + wag, -23), 1.9, Paint()..color = const Color(0xFFF2CFA8));

  // 뱃머리 등
  c.drawLine(
      const Offset(31, 0),
      const Offset(31, -36),
      Paint()
        ..color = const Color(0xFF5E493A)
        ..strokeWidth = 2);
  drawLantern(c, 31, -27, .5, t);

  // 나무 배 몸통
  c.drawPath(
      Path()
        ..moveTo(-38, -6)
        ..quadraticBezierTo(0, 3, 38, -8)
        ..quadraticBezierTo(33, 9, 22, 12)
        ..lineTo(-22, 12)
        ..quadraticBezierTo(-33, 9, -38, -6)
        ..close(),
      Paint()
        ..shader = Gradient.linear(
            const Offset(-38, 0), const Offset(38, 0), const [Color(0xFF5A4334), Color(0xFFA67B52)]));
  c.drawPath(
      Path()
        ..moveTo(-38, -6)
        ..quadraticBezierTo(0, 3, 38, -8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = const Color(0xFFD9B384));
  // 창문의 별을 닮은 뱃머리 별
  drawStar(c, 19, 4.5, 3.8, const Color(0xFFFFE6A0));

  for (final from in const [0.0, .4]) {
    final k = (horn - from) / .5;
    if (horn < 0 || k < 0 || k > 1) continue;
    for (final r in const [12.0, 19.0, 26.0]) {
      c.drawArc(
          Rect.fromCircle(center: const Offset(6, -26), radius: r * (.7 + .5 * k)),
          -math.pi * .8,
          math.pi * .6,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..color = rgba(255, 236, 190, .9 * (1 - k)));
    }
  }
  c.restore();
}

/// 한복 차림의 작은 사람. (x, y)는 발치, [h]는 키입니다.
void _figure(Canvas c, double x, double y, double h, Color skirt, Color top) {
  final r = h * .17;
  c.drawPath(
      Path()
        ..moveTo(x - h * .27, y)
        ..quadraticBezierTo(x - h * .24, y - h * .5, x, y - h * .62)
        ..quadraticBezierTo(x + h * .24, y - h * .5, x + h * .27, y)
        ..close(),
      Paint()..color = skirt);
  c.drawOval(Rect.fromCenter(center: Offset(x, y - h * .58), width: h * .36, height: h * .26), Paint()..color = top);
  c.drawCircle(Offset(x, y - h * .83), r, Paint()..color = const Color(0xFFF2CFA8));
  c.drawPath(
      Path()
        ..addArc(Rect.fromCircle(center: Offset(x, y - h * .86), radius: r * 1.12), math.pi * .98, math.pi * 1.04)
        ..close(),
      Paint()..color = const Color(0xFF2A2230));
}
