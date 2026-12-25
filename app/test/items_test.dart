// 물수제비 돌과 연잎.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/art.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/items.dart';
import 'package:river_lantern/level.dart';
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show frames, makeGame, quietGame;

class _Heard extends Sfx {
  _Heard() : super(muted: true);
  final names = <String>[];
  @override
  void play(String file, {double volume = 1}) => names.add(file);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Pattern pattern(String name) => patterns.firstWhere((p) => p.name == name);
  Obstacle rock(double x, double y) => Obstacle.rock(x, y, 18, const [(0, 1)]);

  /// 배 바로 앞에 놓아 다음 순간 줍게 합니다.
  void give(RiverGame g, PickupKind k) {
    g.pickups = [Pickup(k, g.boatX, g.boatY)];
    g.update(RiverGame.step);
  }

  group('물수제비 돌', () {
    test('주우면 배 자리에서 앞으로 곧게 날아가 같은 줄의 바위와 통나무만 치운다', () async {
      final g = await quietGame();
      final x = g.boatX;
      final side = rock(x + 90, 200);
      g.obs = [rock(x + 6, 300), Obstacle.log(x - 40, 120, 90, 20, 0), side];
      give(g, PickupKind.stone);
      expect((g.pickups.length, g.stones.length), (0, 1));
      g.aim(g.bank);
      frames(g, 50);
      expect(g.obs, [side]);
      expect(g.lives.value, maxLives);
      frames(g, 40);
      expect(g.stones, isEmpty, reason: '화면 위로 나가면 사라짐');
    });

    test('한 번에 여러 개를 치우면 점수가 10, 20, 30으로 커지고 연속 배율이 곱해진다', () async {
      final g = await quietGame();
      g.obs = [rock(g.boatX, 380), rock(g.boatX, 260), rock(g.boatX, 140)];
      final before = g.bonus;
      give(g, PickupKind.stone);
      frames(g, 60);
      expect((g.obs.length, g.bonus - before), (0, 60));

      final h = await quietGame();
      h.obs = [rock(h.boatX, 300)];
      h.chain = 5;
      h.chainT = chainWindow;
      final b = h.bonus;
      give(h, PickupKind.stone);
      frames(h, 40);
      expect(h.bonus - b, 20);
    });

    test('다리 기둥은 부수지 못하고 튕겨 사라지며, 소용돌이는 스쳐 지나간다', () async {
      final g = await quietGame();
      final pillar = Obstacle.pillar(g.boatX - 13, 250, 26, 46), behind = rock(g.boatX, 120);
      g.obs = [Obstacle.whirl(g.boatX, 360), pillar, behind];
      give(g, PickupKind.stone);
      frames(g, 30);
      expect(g.obs, hasLength(3));
      expect(g.stones, isEmpty);
    });

    test('배보다 뒤에 있는 것과 화면 위 밖에 있는 것은 치우지 않는다', () async {
      final g = await quietGame();
      final below = rock(g.boatX, g.boatY + 60), above = rock(g.boatX, -400);
      g.obs = [below, above];
      give(g, PickupKind.stone);
      frames(g, 20);
      expect(g.obs, contains(below));
      expect(g.obs, contains(above));
    });
  });

  group('연잎', () {
    test('한 번 부딪혀도 배를 잃지 않고, 장애물을 밀어내며 점수를 얻고, 연속도 이어진다', () async {
      final g = await quietGame();
      g.chain = 5;
      g.chainT = chainWindow;
      give(g, PickupKind.leaf);
      expect(g.leaf, isTrue);
      final before = g.bonus;
      g.obs = [rock(g.boatX, g.boatY)];
      g.update(RiverGame.step);
      expect((g.lives.value, g.leaf, g.obs.length, g.chain), (maxLives, false, 0, 5));
      expect(g.bonus - before, 30);
      expect(g.flash, 0);
      // 두 번째는 막아 주지 않습니다.
      frames(g, 120);
      g.obs = [rock(g.boatX, g.boatY)];
      g.update(RiverGame.step);
      expect(g.lives.value, maxLives - 1);
    });

    test('다리 기둥과 소용돌이에 닿으면 빠져나갈 때까지 지켜 준다', () async {
      for (final make in <Obstacle Function(RiverGame)>[
        (g) => Obstacle.pillar(g.boatX - 13, g.boatY - 40, 26, 46),
        (g) => Obstacle.whirl(g.boatX, g.boatY),
      ]) {
        final g = await quietGame();
        give(g, PickupKind.leaf);
        g.obs = [make(g)];
        frames(g, 60);
        expect((g.lives.value, g.leaf), (maxLives, false));
      }
    });

    test('무적인 동안에는 연잎을 쓰지 않는다', () async {
      final g = await quietGame();
      give(g, PickupKind.leaf);
      g.inv = 1;
      g.obs = [rock(g.boatX, g.boatY)];
      g.update(RiverGame.step);
      expect((g.lives.value, g.leaf), (maxLives, true));
    });

    test('연잎이 막아 줘도 기둥에 닿은 다리에는 등이 걸리지 않는다', () async {
      final g = await makeGame(saved: {
        for (final i in [1, 2]) ...{'river-lantern-letter$i': 9, 'river-lantern-letter$i-reply': true},
      });
      g.start();
      g.untilNext = 1e9;
      g.dist = 670;
      frames(g, 1);
      g.spawnPattern(pattern('돌다리'));
      g.untilNext = 1e9;
      final d = g.decks.single;
      expect(d.left, isNot(0));
      g.leaf = true;
      for (var i = 0; i < 900 && !d.passed; i++) {
        g.boatX = g.boatTx = g.W / 2;
        g.update(1 / 60);
      }
      expect((d.passed, d.touched, d.hung, g.lamps.value, g.lives.value), (true, true, 0, 0, maxLives));
    });

    test('부딪히지 않으면 시간이 지나도 남아 있고, 새 판에서는 없다', () async {
      final g = await quietGame();
      give(g, PickupKind.leaf);
      frames(g, 60 * 30);
      expect(g.leaf, isTrue);
      g.start();
      expect(g.leaf, isFalse);
      give(g, PickupKind.leaf);
      g.pause();
      g.toMenu();
      expect(g.leaf, isFalse);
    });
  });

  group('나오는 때', () {
    test('다리 앞에는 아무것도 띄우지 않고, 연잎을 두른 동안에는 새 연잎이 나오지 않는다', () async {
      for (final worn in [false, true]) {
        var items = 0, bridges = 0;
        for (var seed = 0; seed < 12; seed++) {
          final g = await makeGame(seed: seed);
          g.start();
          g.dist = 700;
          while (g.dist < 2000) {
            g.inv = 1e9;
            g.leaf = worn;
            final had = g.pickups.toSet(), decks = g.decks.toSet();
            g.update(1 / 60);
            final fresh = g.pickups.where((k) => !had.contains(k)).toList();
            items += fresh.length;
            if (worn) expect(fresh.where((k) => k.kind == PickupKind.leaf), isEmpty, reason: 'seed $seed');
            if (g.decks.any((d) => !decks.contains(d))) {
              bridges++;
              expect(fresh, isEmpty, reason: 'seed $seed');
            }
          }
        }
        expect((items > 10, bridges > 10), (true, true), reason: '줍는 것 $items, 다리 $bridges');
      }
    });

    test('돌은 치울 수 있는 장애물과 같은 줄에, 그 장애물보다 먼저 온다', () async {
      final g = await quietGame();
      for (final p in patterns.where((p) => p.items.any((i) => i.type == ItemType.rock))) {
        for (final mirror in [false, true]) {
          g.obs = [];
          g.pickups = [];
          g.spawnPattern(p, mirror: mirror, pickup: PickupKind.stone);
          final k = g.pickups.single;
          expect(k.y, lessThan(0), reason: '화면 밖에서 흘러 들어옴');
          final near = g.obs.where((o) => g.gapTo(o, k.x, o.isRect ? o.y : o.y) < 0);
          expect(near, isNotEmpty, reason: p.name);
          expect(g.obs.every((o) => o.y < k.y - 100), isTrue, reason: p.name);
        }
      }
    });

    test('한 줄에 여러 개가 있으면 그 줄에 놓여 한 번에 치울 수 있다', () async {
      final g = await quietGame();
      for (final mirror in [false, true]) {
        for (var i = 0; i < 20; i++) {
          g.obs = [];
          g.pickups = [];
          g.spawnPattern(pattern('지그재그'), mirror: mirror, pickup: PickupKind.stone);
          expect(g.obs.where((o) => g.gapTo(o, g.pickups.single.x, o.y) < 0), hasLength(2));
        }
      }
    });

    test('가끔만 나온다: 2분 동안 5~12번, 한 번에 하나씩. 60m 전에는 없다', () async {
      final kinds = <PickupKind>{};
      for (var seed = 0; seed < 8; seed++) {
        final g = await makeGame(seed: seed);
        g.start();
        final seen = <Pickup>{};
        for (var i = 0; i < 120 * 60; i++) {
          g.inv = 1e9;
          g.boatX = g.boatTx = g.bank + 14;
          g.update(1 / 60);
          if (g.pickups.isNotEmpty && seen.add(g.pickups.last)) {
            expect(g.pickups, hasLength(1));
            expect(g.dist, greaterThanOrEqualTo(60));
            kinds.add(g.pickups.last.kind);
          }
          g.leaf = false;
        }
        expect(seen.length, inInclusiveRange(5, 12), reason: 'seed $seed');
      }
      expect(kinds, PickupKind.values.toSet());
    });

    test('편지 연습과 튜토리얼에는 저절로 나오지 않는다', () async {
      final g = await makeGame(seed: 1, saved: {
        'river-lantern-letter1': 5, 'river-lantern-letter1-reply': true, 'river-lantern-reached': 2, //
      });
      g.startPractice();
      expect(g.practice, isNotNull);
      for (var i = 0; i < 60 * 40 && g.phase.value == Phase.play; i++) {
        g.inv = 1e9;
        g.update(1 / 60);
        expect(g.pickups, isEmpty);
      }
      g.startLesson();
      for (var i = 0; i < 60 * 20; i++) {
        g.update(1 / 60);
        expect(g.pickups, isEmpty);
      }
    });

    test('화면 크기가 바뀌어도 줍는 것과 날아가는 돌이 배와의 거리를 지킨다', () async {
      final g = await quietGame();
      g.pickups = [Pickup(PickupKind.leaf, g.laneX(.5), 100)];
      g.stones = [SkipStone(g.laneX(.5), 200)];
      final a = g.boatY - g.pickups.single.y, b = g.boatY - g.stones.single.y;
      g.onGameResize(Vector2(700, 900));
      expect(g.boatY - g.pickups.single.y, closeTo(a, 1e-6));
      expect(g.boatY - g.stones.single.y, closeTo(b, 1e-6));
      expect(g.pickups.single.x, closeTo(g.laneX(.5), 1e-6));
    });
  });

  test('처음 보는 것에는 이름을 붙이고, 한 번 주운 뒤에는 붙이지 않는다', () async {
    final g = await quietGame();
    expect(g.labelFor(PickupKind.stone), '물수제비 돌');
    expect(g.labelFor(PickupKind.leaf), '연잎');
    give(g, PickupKind.stone);
    expect((g.labelFor(PickupKind.stone), g.labelFor(PickupKind.leaf)), (null, '연잎'));
    final again = RiverGame(await Store.open(), Sfx(muted: true));
    expect(again.labelFor(PickupKind.stone), isNull);
  });

  test('돌, 물보라, 연잎 소리를 낸다', () async {
    final s = _Heard();
    final g = await makeGame(sfx: s);
    g.start();
    g.untilNext = 1e9;
    g.obs = [rock(g.boatX, 300)];
    give(g, PickupKind.stone);
    frames(g, 40);
    give(g, PickupKind.leaf);
    expect(s.names, containsAllInOrder(['skip.wav', 'splash.wav', 'leaf.wav']));
    for (final n in ['skip.wav', 'splash.wav', 'leaf.wav']) {
      expect(Sfx.files, contains(n));
    }
  });

  group('그림', () {
    late Art art;

    /// 세 구간의 빈 강에 [set]으로 물건을 놓고 그린 뒤, 한 점의 색(r, g, b)을 읽는 함수를 돌려줍니다.
    Future<void> eachTheme(WidgetTester t, void Function(RiverGame) set,
        void Function(RiverGame, (int, int, int) Function(double, double)) check) async {
      art = (await t.runAsync(Art.load))!;
      await t.runAsync(() => art.boats(1));
      for (final m in [30.0, 340.0, 700.0]) {
        SharedPreferences.setMockInitialValues({'river-lantern-tutorial': true, 'river-lantern-xp': 1500});
        final g = RiverGame(await Store.open(), Sfx(muted: true), art: art, seed: 4)..onGameResize(Vector2(390, 660));
        g.start();
        g.untilNext = 1e9;
        g.dist = m;
        frames(g, 200);
        g.flies = [];
        g.streaks = [];
        set(g);
        final rec = ui.PictureRecorder();
        g.render(ui.Canvas(rec));
        final ByteData d = (await t.runAsync(() async => (await (await rec.endRecording().toImage(390, 660)).toByteData())!))!;
        check(g, (x, y) {
          final i = (y.round() * 390 + x.round()) * 4;
          return (d.getUint8(i), d.getUint8(i + 1), d.getUint8(i + 2));
        });
      }
    }

    testWidgets('물수제비 돌은 종이배처럼 밝고 따뜻한 색이라 바위와 구별된다', (t) async {
      await eachTheme(t, (g) => g.pickups = [Pickup(PickupKind.stone, 120, 200)], (g, at) {
        for (final (dx, dy) in [(0, 0), (-6, -2), (6, 1)]) {
          final (r, _, b) = at(120.0 + dx, 200.0 + dy);
          expect(r, greaterThan(150));
          expect(r - b, greaterThan(15), reason: '$dx, $dy');
        }
      });
    });

    testWidgets('연잎 그릇의 앞쪽이 배 밑을 감싸고, 돛과 배 몸통은 보인다', (t) async {
      await eachTheme(t, (g) {
        g.leaf = true;
        g.leafT = 5;
      }, (g, at) {
        // 배 밑은 y + 12까지 그려집니다. 그 바로 위까지 잎이 덮습니다.
        for (final (dx, dy) in [(0.0, 10.0), (-4.0, 14.0), (4.0, 14.0), (0.0, 20.0)]) {
          final (r, gr, b) = at(g.boatX + dx, g.boatY + dy);
          expect((gr > r, gr > b, r < 150), (true, true, true), reason: '앞쪽 잎 $dx, $dy');
        }
        for (final (dx, dy) in [(4.0, -20.0), (-8.0, 3.0), (8.0, 3.0)]) {
          expect(at(g.boatX + dx, g.boatY + dy).$1, greaterThan(150), reason: '배 $dx, $dy');
        }
      });
    });

    testWidgets('연잎을 두르면 배의 물살이 잎 위에 겹치지 않는다', (t) async {
      await eachTheme(t, (g) {
        g.leaf = true;
        g.leafT = 5;
      }, (g, at) {
        // 물살은 밝은 크림색이라 파랑이 많고, 잎과 금빛 잎맥은 파랑이 적습니다.
        var cream = 0;
        for (var dx = -24.0; dx <= 24; dx += 1) {
          for (var dy = 14.0; dy <= 22; dy += 1) {
            if (at(g.boatX + dx, g.boatY + dy).$3 > 125) cream++;
          }
        }
        expect(cream, lessThan(5));
      });
    });
  });
}
