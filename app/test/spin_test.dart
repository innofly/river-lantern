// 소용돌이에 닿으면 빙빙 돌다가 튕겨 나가는 것. 배는 잃지 않고 연속만 끊깁니다.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/art.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/items.dart';
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show frames, makeGame, quietGame;

const dt = RiverGame.step;

/// 소용돌이 하나에 막 빨려 든 순간의 게임.
Future<RiverGame> caught({int seed = 1, double width = 390, double at = .5, bool still = false}) async {
  final g = await makeGame(seed: seed, width: width);
  g.reduceMotion = still;
  g.start();
  g.untilNext = 1e9;
  g.boatX = g.laneX(at);
  g.aim(g.boatX, down: true);
  g.obs = [Obstacle.whirl(g.boatX + 4, g.boatY - 30)];
  while (g.spin == null) {
    g.update(dt);
    expect(g.obs.single.y, lessThan(g.boatY + 30), reason: '빨려 들지 않음');
  }
  return g;
}

/// 튕겨 나와 물에 내려앉을 때까지 돌리고 걸린 시간을 돌려줍니다.
double land(RiverGame g, [void Function()? each]) {
  var time = 0.0;
  while (g.spin != null) {
    g.update(dt);
    time += dt;
    each?.call();
    expect(time, lessThan(4));
  }
  return time;
}

class _Heard extends Sfx {
  _Heard() : super(muted: true);
  final names = <String>[];
  @override
  void play(String file, {double volume = 1}) => names.add(file);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Obstacle rock(double x, double y) => Obstacle.rock(x, y, 20, const [(0, 1)]);

  test('빨려 들면 배는 잃지 않고 연속만 끊긴다', () async {
    final g = await quietGame();
    g.chain = 12;
    g.chainT = 3;
    g.obs = [Obstacle.whirl(g.boatX, g.boatY)];
    g.update(dt);
    expect((g.spin != null, g.chain, g.lives.value, g.phase.value), (true, 0, maxLives, Phase.play));
    // 마지막 배여도 끝나지 않습니다.
    land(g);
    g.lives.value = 1;
    g.inv = 0;
    g.obs = [Obstacle.whirl(g.boatX, g.boatY)];
    g.update(dt);
    land(g);
    expect((g.lives.value, g.phase.value), (1, Phase.play));
  });

  test('가운데를 두 바퀴 돌며 작아지다가 나오고, 다 합쳐 2초를 넘지 않는다', () async {
    final g = await caught();
    final w = g.obs.single;
    double angle() {
      final (x, y, _, _) = g.boatPose();
      return math.atan2((y - w.y) / .64, x - w.x);
    }

    var turned = 0.0, last = angle(), least = 1.0;
    final time = land(g, () {
      final s = g.spin;
      if (s == null || s.tossing) return;
      final a = angle();
      turned += math.atan2(math.sin(a - last), math.cos(a - last));
      last = a;
      least = math.min(least, s.scale);
    });
    expect(turned.abs(), inInclusiveRange(2 * 2 * math.pi - 1, 2 * 2 * math.pi + 1));
    expect(least, inInclusiveRange(.5, .8));
    expect(time, inInclusiveRange(1.2, 2.0));
  });

  test('빨려 드는 순간부터 내려앉을 때까지 배가 순간 이동하지 않는다', () async {
    for (final still in [false, true]) {
      for (var seed = 0; seed < 6; seed++) {
        final g = await makeGame(seed: seed);
        g.reduceMotion = still;
        g.setDiff('hard');
        g.start();
        g.untilNext = 1e9;
        g.obs = [Obstacle.whirl(g.boatX + 10, g.boatY - 60)];
        var (px, py, _, _) = g.boatPose();
        for (var i = 0; i < 640; i++) {
          g.update(dt);
          final (x, y, _, _) = g.boatPose();
          expect(math.sqrt(math.pow(x - px, 2) + math.pow(y - py, 2)), lessThan(4), reason: 'seed $seed, $i');
          (px, py) = (x, y);
        }
        expect((g.obs.isEmpty, g.spin, g.lives.value), (true, null, maxLives));
      }
    }
  });

  test('도는 동안 강이 거의 멈추고, 나오면 원래 빠르기로 돌아온다', () async {
    final g = await makeGame(seed: 1);
    g.start();
    g.untilNext = 1e9;
    g.t = 60;
    frames(g, 2);
    final before = g.speed;
    g.obs = [Obstacle.whirl(g.boatX, g.boatY)];
    frames(g, 30);
    expect(g.spin, isNotNull);
    expect(g.speed, lessThan(before * .1));
    land(g);
    frames(g, 90);
    expect(g.speed, greaterThanOrEqualTo(before));
  });

  test('도는 동안에는 끌어도 움직이지 않고 부딪히거나 줍지 않으며, 나오면 바로 움직인다', () async {
    final g = await caught();
    g.pickups = [Pickup(PickupKind.leaf, g.boatX, g.boatY)];
    g.obs.add(rock(g.boatX, g.boatY));
    g.lans.add(Lantern(g.boatX, g.boatY, 0));
    final got = g.got;
    while (!(g.spin?.tossing ?? true)) {
      g.aim(g.W);
      g.update(dt);
      expect((g.boatX - g.obs.first.x).abs(), lessThan(50));
      expect((g.leaf, g.lives.value, g.got), (false, maxLives, got));
    }
    g.obs.removeWhere((o) => o.kind == Kind.rock);
    g.pickups = [];
    land(g);
    // 손가락이 가만히 있으면 내려앉은 자리에 머뭅니다.
    final x = g.boatX;
    frames(g, 20);
    expect(g.boatX, closeTo(x, 1));
    final to = x > g.W / 2 ? x - 80 : x + 80;
    g.aim(to);
    frames(g, 40);
    expect(g.boatX, closeTo(to, 2));
  });

  test('손가락을 댄 채 튕겨 나오면 조금 떨리는 정도로는 끌려가지 않고, 움직이거나 다시 누르면 따라간다', () async {
    for (final again in [false, true]) {
      final g = await caught();
      final finger = g.obs.single.x - 4; // 빨려 들기 전에 댄 자리. 도는 동안에는 가만히 있었습니다.
      land(g);
      final x = g.boatX;
      for (var i = 0; i < 40; i++) {
        g.aim(finger + (i.isEven ? 3 : -3));
        g.update(dt);
      }
      expect(g.boatX, closeTo(x, 1));
      final to = again ? finger : finger + (finger > x ? 20 : -20);
      again ? g.aim(to, down: true) : g.aim(to);
      frames(g, 40);
      expect(g.boatX, closeTo(to, 2));
      // 한 번 움직인 뒤에는 작은 움직임도 그대로 따라갑니다.
      g.aim(to + 3);
      frames(g, 40);
      expect(g.boatX, closeTo(to + 3, 1));
    }
  });

  test('빨려 드는 소리와 튕겨 나오는 물보라 소리를 낸다', () async {
    final s = _Heard();
    final g = await makeGame(sfx: s, seed: 1);
    g.start();
    g.untilNext = 1e9;
    g.obs = [Obstacle.whirl(g.boatX, g.boatY)];
    frames(g, 120);
    expect(s.names, containsAllInOrder(['whirl.wav', 'splash.wav']));
    expect(s.names, isNot(contains('hit.wav')));
    expect(Sfx.files, contains('whirl.wav'));
  });

  test('좌우와 거리가 그때그때 다르고, 소용돌이에서 떨어진 강 안쪽에 내려앉는다', () async {
    for (final width in [320.0, 390.0, 1024.0]) {
      for (final at in [.0, .5, 1.0]) {
        final spots = <int>{};
        var left = 0;
        for (var seed = 0; seed < 24; seed++) {
          final g = await caught(seed: seed, width: width, at: at);
          final x = g.obs.single.x;
          land(g);
          expect(g.boatX, inInclusiveRange(g.bank + RiverGame.edgeReach, g.W - g.bank - RiverGame.edgeReach));
          expect((g.boatX - x).abs(), greaterThanOrEqualTo(50), reason: '폭 $width, $at');
          spots.add(g.boatX.round());
          if (g.boatX < x) left++;
        }
        expect(spots.length, greaterThan(5), reason: '폭 $width, $at');
        if (at == .5) expect(left, inInclusiveRange(5, 19), reason: '폭 $width');
      }
    }
  });

  test('한쪽이 막혀 있으면 늘 비어 있는 쪽으로 나온다', () async {
    for (final side in [-1, 1]) {
      for (var seed = 0; seed < 12; seed++) {
        final g = await caught(seed: seed);
        for (var d = 40.0; d < 200; d += 36) {
          g.obs.add(rock(g.boatX + side * d, g.boatY - 110));
        }
        final x = g.obs.first.x;
        land(g);
        expect((g.boatX - x).sign, -side, reason: 'seed $seed');
      }
    }
  });

  test('실제 강에서 빈자리에 내려앉고, 그 뒤 1초 동안은 가만히 있어도 배를 잃지 않는다', () async {
    var times = 0, bad = 0;
    for (final d in ['normal', 'hard']) {
      for (var seed = 0; seed < 14; seed++) {
        final g = await makeGame(seed: seed);
        g.setDiff(d);
        g.start();
        g.dist = 310;
        while (g.dist < 1500) {
          // 앞에 있는 소용돌이를 일부러 찾아갑니다.
          final w = g.obs.where((o) => o.kind == Kind.whirl && !o.used && o.y < g.boatY).toList();
          if (w.isNotEmpty) g.aim(w.reduce((a, b) => a.y > b.y ? a : b).x);
          g.inv = w.isNotEmpty && (w.last.y - g.boatY).abs() < 90 ? 0 : 1;
          g.lives.value = maxLives;
          g.leaf = false;
          g.update(dt);
          if (g.spin == null) continue;
          land(g);
          times++;
          var hit = false;
          for (var i = 0; i < 240; i++) {
            g.boatTx = g.boatX;
            g.update(dt);
            hit = hit || i < 120 && g.obs.any((o) => !o.used && g.gapTo(o, g.boatX, g.boatY - 2) < 0);
          }
          if (hit || g.lives.value < maxLives) bad++;
        }
      }
    }
    expect(times, greaterThan(40));
    expect(bad, 0, reason: '$times번 가운데 $bad번');
  });

  test('나온 직후 잠깐은 부딪히지 않고, 같은 소용돌이는 다시 끌어당기지 않고 사그라든다', () async {
    final g = await caught();
    final w = g.obs.single;
    land(g);
    expect(g.inv, greaterThan(.9));
    expect((g.obs.contains(w), w.used), (true, true));
    g.inv = 0;
    g.boatX = g.boatTx = w.x;
    w.y = g.boatY;
    g.update(dt);
    expect(g.spin, isNull);
    g.boatX = g.boatTx = w.x + 30;
    g.update(dt);
    expect(g.boatX, w.x + 30);
    frames(g, 60);
    expect(g.obs, isEmpty);
  });

  test("'동작 줄이기'에서는 돌거나 튀어 오르지 않고 옆으로 밀려난다", () async {
    final g = await caught(still: true);
    final time = land(g, () {
      final s = g.spin;
      if (s == null) return;
      expect((s.scale, s.face, s.lift), (1, 1, 0));
    });
    expect(time, lessThan(1.2));
  });

  test('도는 중에 그만두거나 새로 시작하면 깨끗이 끝난다', () async {
    final g = await caught();
    frames(g, 10);
    g.pause();
    final pose = g.boatPose();
    g.update(dt);
    expect(g.boatPose().$1, pose.$1);
    g.resume();
    expect(g.spin, isNotNull);
    g.pause();
    g.toMenu();
    expect(g.spin, isNull);
    final h = await caught();
    h.start();
    expect(h.spin, isNull);
    h.untilNext = 1e9;
    frames(h, 2);
    expect(h.speed, greaterThan(100));
  });

  test('도는 중에 화면 크기가 바뀌어도 새 강 안에 내려앉는다', () async {
    for (final (from, to) in [(390.0, 820.0), (820.0, 344.0)]) {
      for (final wait in [30, 300]) {
        final g = await caught(width: from);
        for (var i = 0; i < wait; i++) {
          g.update(dt);
        }
        g.onGameResize(Vector2(to, 700));
        land(g);
        expect(g.boatX, inInclusiveRange(g.bank + RiverGame.edgeReach, g.W - g.bank - RiverGame.edgeReach));
      }
    }
  });

  testWidgets('그림이 있든 없든 도는 배를 오류 없이 그린다', (t) async {
    SharedPreferences.setMockInitialValues({});
    final art = (await t.runAsync(Art.load))!;
    for (final a in [art, null]) {
      final g = RiverGame(await Store.open(), Sfx(muted: true), art: a, seed: 1)..onGameResize(Vector2(390, 700));
      g.start();
      g.untilNext = 1e9;
      g.obs = [Obstacle.whirl(g.boatX, g.boatY)];
      for (var i = 0; i < 480; i++) {
        g.update(dt);
        if (i % 10 != 0) continue;
        final rec = ui.PictureRecorder();
        g.render(ui.Canvas(rec));
        rec.endRecording().dispose();
      }
      expect(g.spin, isNull);
    }
  });
}
