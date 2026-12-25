// 장애물 패턴과 구간(달빛 갈대밭, 연꽃 못, 가을 축제) 정의.
import 'dart:ui';
import 'theme.dart' show ThemeId;

export 'theme.dart' show ThemeId;

/// 패턴 안의 물체 하나.
///
/// [x]는 강폭 안의 가로 위치(0 = 왼쪽, 1 = 오른쪽, -1 = 무작위)이고,
/// [dy]는 패턴 시작선보다 얼마나 위(= 나중에 내려옴)에 놓이는지(px)입니다.
class Item {
  const Item.rock(this.x, this.dy, [this.size = 18])
      : type = ItemType.rock,
        vx = 0;
  const Item.log(this.x, this.dy, this.size, [this.vx = 0]) : type = ItemType.log;
  const Item.lantern(this.x, this.dy)
      : type = ItemType.lantern,
        size = 0,
        vx = 0;
  const Item.whirl(this.x, this.dy)
      : type = ItemType.whirl,
        size = 0,
        vx = 0;
  const Item.pillar(this.x, this.dy)
      : type = ItemType.pillar,
        size = 0,
        vx = 0;
  const Item.deck(this.dy)
      : type = ItemType.deck,
        x = 0,
        size = 0,
        vx = 0;

  final ItemType type;
  final double x, dy;

  /// 바위는 반지름(px), 통나무는 강폭에 대한 길이 비율.
  final double size;

  /// 통나무의 가로 속도(px/s).
  final double vx;
}

enum ItemType { rock, log, lantern, whirl, pillar, deck }

class Pattern {
  const Pattern(this.name, this.tier, this.weight, this.length, this.items);

  final String name;

  /// 이 단계(0 달빛 갈대밭, 1 연꽃 못, 2 가을 축제)부터 나옵니다.
  final int tier;
  final int weight;

  /// 패턴이 차지하는 세로 길이(px). 다음 패턴은 여기에 간격을 더한 만큼 뒤에 나옵니다.
  final double length;
  final List<Item> items;
}

const patterns = <Pattern>[
  // ---- 달빛 갈대밭 (처음부터) ----
  Pattern('바위 하나', 0, 3, 40, [Item.rock(-1, 0, 20)]),
  Pattern('넓은 문', 0, 2, 40, [Item.rock(.14, 0), Item.rock(.86, 0), Item.lantern(.5, 0)]),
  Pattern('등불 사선', 0, 2, 170, [
    Item.lantern(.3, 0), Item.lantern(.4, 40), Item.lantern(.5, 80), Item.lantern(.6, 120), Item.lantern(.7, 160),
  ]),
  Pattern('통나무 뒤 등불', 0, 2, 60, [Item.log(.3, 0, .45), Item.lantern(.3, 55)]),
  Pattern('지그재그', 0, 2, 250, [
    Item.rock(.25, 0), Item.lantern(.75, 0),
    Item.rock(.75, 120), Item.lantern(.25, 120),
    Item.rock(.25, 240), Item.lantern(.75, 240),
  ]),
  Pattern('엇갈린 바위', 0, 1, 100, [Item.rock(.3, 0, 20), Item.lantern(.72, 0), Item.rock(.7, 95, 20)]),

  // ---- 연꽃 못부터 ----
  Pattern('통나무 슬라럼', 1, 2, 150, [
    Item.log(.3, 0, .5), Item.lantern(.85, 0),
    Item.log(.7, 140, .5), Item.lantern(.15, 140),
  ]),
  Pattern('좁은 틈', 1, 2, 40, [
    Item.rock(.05, 0, 20), Item.rock(.5, 0, 20), Item.rock(.95, 0, 20),
    Item.lantern(.275, 0), Item.lantern(.725, 0),
  ]),
  Pattern('소용돌이', 1, 2, 60, [Item.whirl(.5, 0), Item.lantern(.18, 0), Item.lantern(.82, 0)]),
  Pattern('사선 바위', 1, 1, 220, [
    Item.rock(.15, 0), Item.rock(.38, 70), Item.rock(.62, 140), Item.rock(.85, 210),
    Item.lantern(.85, 0), Item.lantern(.15, 210),
  ]),
  Pattern('소용돌이와 통나무', 1, 1, 120, [Item.whirl(.28, 0), Item.log(.75, 120, .35)]),

  // ---- 가을 축제부터 ----
  // 등불은 다리에 가리지 않도록 상판 아래(기둥 사이)에 둡니다.
  Pattern('돌다리', 2, 2, 86, [
    Item.lantern(.29, 0), Item.lantern(.71, 0),
    Item.deck(26), Item.pillar(.08, 26), Item.pillar(.5, 26), Item.pillar(.92, 26),
  ]),
  // 통나무가 옆으로 흐르므로, 다음 패턴과 겹쳐 길이 막히지 않게 뒤를 더 비웁니다.
  Pattern('움직이는 통나무', 2, 2, 210, [Item.log(.3, 0, .4, 50), Item.lantern(.5, 75), Item.log(.7, 150, .4, -50)]),
  Pattern('소용돌이 둘', 2, 1, 180, [Item.whirl(.25, 0), Item.lantern(.5, 85), Item.whirl(.75, 170)]),
  Pattern('등불 축제', 2, 1, 90, [
    Item.lantern(.2, 80), Item.lantern(.35, 40), Item.lantern(.5, 0), Item.lantern(.65, 40), Item.lantern(.8, 80),
  ]),
];

/// 그림 파일이 없을 때(테스트 등) 코드로 그리는 강둑 장식 종류.
enum Decor { reeds, pond, festival }

class Section {
  const Section(this.name, this.theme, this.decor, this.water, this.bank, this.shore);

  final String name;

  /// 이 구간의 화면 테마(theme.dart).
  final ThemeId theme;
  final Decor decor;

  /// 강물 위·가운데·아래 색.
  final List<Color> water;
  final Color bank, shore;
}

const sections = <Section>[
  Section('달빛 갈대밭', ThemeId.moonlight, Decor.reeds, [Color(0xFF0B2638), Color(0xFF0F3147), Color(0xFF0A2233)], Color(0xFF0C1D17),
      Color(0x3896BEAA)),
  Section('연꽃 못', ThemeId.hanji, Decor.pond, [Color(0xFF0A2A2E), Color(0xFF0E3A3A), Color(0xFF092427)], Color(0xFF0A1A12),
      Color(0x3896C8A0)),
  Section('가을 축제', ThemeId.festival, Decor.festival, [Color(0xFF181A38), Color(0xFF22264A), Color(0xFF131530)], Color(0xFF1B1410),
      Color(0x40D2AA82)),
];

/// 구간 경계(m). 마지막 구간 뒤로는 [loopLength]마다 처음 구간부터 다시 돕니다.
const sectionStarts = [0.0, 300.0, 650.0];
const loopLength = 400.0;

/// [idx]번째 구간(sectionIndexAt의 값)이 시작하는 거리(m).
double sectionStartMeters(int idx) =>
    idx < sectionStarts.length ? sectionStarts[idx] : sectionStarts[2] + loopLength * (idx - 2);

/// 지금까지 간 거리(m)로 몇 번째 구간인지 계산합니다. 0, 1, 2, 3(= 다시 달빛 갈대밭) ...
int sectionIndexAt(double meters) {
  if (meters < sectionStarts[1]) return 0;
  if (meters < sectionStarts[2]) return 1;
  final end = sectionStarts[2] + loopLength;
  if (meters < end) return 2;
  return 3 + ((meters - end) / loopLength).floor();
}
