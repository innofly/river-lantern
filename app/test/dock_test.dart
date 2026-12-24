// 출발 나루의 등불길과 첫 후일담 편지, 밤배.
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/dock.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/letters.dart';
import 'package:river_lantern/main.dart';
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 세 편지를 모두 읽고 엽서까지 본 상태.
const cardSeen = <String, Object>{
  'river-lantern-letter1': 5,
  'river-lantern-letter1-reply': true,
  'river-lantern-letter2': 3,
  'river-lantern-letter2-reply': true,
  'river-lantern-letter3': 1,
  'river-lantern-letter3-reply': true,
  'river-lantern-lamps': 1,
  'river-lantern-lamp': 1,
};

Future<RiverGame> gameWith(Map<String, Object> saved, {Size size = const Size(390, 760), int seed = 1}) async {
  SharedPreferences.setMockInitialValues({'river-lantern-tutorial': true, ...saved});
  final game = RiverGame(await Store.open(), Sfx(muted: true), seed: seed);
  game.onGameResize(Vector2(size.width, size.height));
  return game;
}

void collect(RiverGame g, int n) {
  for (var i = 0; i < n; i++) {
    g.lans = [Lantern(g.boatX, g.boatY - 2, 0)];
    g.update(1 / 60);
  }
}

/// 부딪혀 판을 끝냅니다.
void finish(RiverGame g) {
  for (var i = 0; i < maxLives; i++) {
    g.inv = 0;
    g.obs = [Obstacle.rock(g.boatX, g.boatY, 20, const [])];
    g.update(1 / 60);
  }
  for (var i = 0; i < 70; i++) {
    g.update(1 / 60);
  }
  expect(g.phase.value, Phase.over);
}

/// 부딪히지 않게 두고 [meters]까지 갑니다. 매 프레임 [each]를 부릅니다.
void sail(RiverGame g, double meters, [void Function()? each]) {
  while (g.dist < meters) {
    g.inv = 1;
    g.update(1 / 60);
    each?.call();
  }
}

void draw(RiverGame g) {
  final rec = ui.PictureRecorder();
  g.render(ui.Canvas(rec));
  rec.endRecording().dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('등불 100개를 채운 다음 판에 등이 차례로 켜지고, 그 뒤로는 처음부터 켜져 있다', () async {
    final g = await gameWith({'river-lantern-lanterns': 97});
    g.start();
    g.untilNext = 1e9;
    expect(g.dockLit, isFalse);
    expect(g.dockGlow(0), 0);
    collect(g, 3);
    expect(g.dockJustGrown, isTrue);
    expect(g.dockLit, isFalse, reason: '켜지는 장면은 다음 판 출발 때');
    finish(g);

    g.start();
    expect((g.dockLit, g.dockOpening, g.dockJustGrown), (true, true, false));
    expect(g.dockGlow(0), 0);
    var on = 0;
    sail(g, 25, () {
      draw(g);
      final n = [for (var i = 0; i < dockPosts; i++) g.dockGlow(i)].where((v) => v > 0).length;
      expect(n, inInclusiveRange(on, on + 1), reason: '하나씩 켜짐');
      on = n;
    });
    expect(on, dockPosts);
    finish(g);

    g.start();
    expect((g.dockLit, g.dockOpening), (true, false));
    expect([for (var i = 0; i < dockPosts; i++) g.dockGlow(i)], everyElement(1));
  });

  test('등이 켜질 때 그 등은 화면 안에 있다', () async {
    for (final size in const [Size(344, 780), Size(375, 560), Size(800, 1180)]) {
      final g = await gameWith({'river-lantern-lanterns': 100}, size: size);
      g.start();
      var seen = 0;
      sail(g, 25, () {
        if (seen < dockPosts && g.dockGlow(seen) > 0) {
          final y = g.boatY - (dockPostMeters(seen) - g.dist) * 45;
          expect(y, inInclusiveRange(40, g.H), reason: '$size $seen번째');
          seen++;
        }
      });
      expect(seen, dockPosts);
    }
  });

  test('튜토리얼과 편지 연습에는 등불길과 밤배가 없다', () async {
    final g = await gameWith({...cardSeen, 'river-lantern-lanterns': 500, 'river-lantern-news': 2, 'river-lantern-reached': 2});
    g.startLesson();
    g.update(1 / 60);
    expect((g.dockLit, g.nightBoat), (false, false));
    draw(g);
    g.toMenu();
    g.startPractice();
    expect((g.practice, g.dockLit, g.nightBoat), (2, false, false));
    expect(g.store.dock, 0);
  });

  test('후일담은 엽서까지 본 뒤, 등불 100개가 넘고, 한 판을 마쳐야 온다', () async {
    Future<int> after(Map<String, Object> saved) async {
      final g = await gameWith(saved);
      expect(g.newsPending, isFalse);
      g.start();
      g.untilNext = 1e9;
      finish(g);
      return g.store.news;
    }

    expect(await after({...cardSeen, 'river-lantern-lanterns': 100}), newsArrived);
    expect(await after({...cardSeen, 'river-lantern-lanterns': 99}), newsNone);
    // 등불을 아무리 모아도 엽서보다 먼저 오지 않습니다.
    expect(await after({...cardSeen, 'river-lantern-letter3-reply': false, 'river-lantern-lanterns': 5000}), newsNone);
    expect(await after({'river-lantern-lanterns': 5000}), newsNone);
    // 읽은 편지가 다시 오지 않습니다.
    expect(await after({...cardSeen, 'river-lantern-lanterns': 500, 'river-lantern-news': newsMet}), newsMet);
  });

  for (final size in const [Size(344, 780), Size(375, 560), Size(390, 760), Size(800, 1180)]) {
    test('$size: 편지를 읽은 다음 판에 밤배를 꼭 만나고, 지나가는 동안 장애물·등불·내 배와 겹치지 않는다', () async {
      for (var seed = 0; seed < 12; seed++) {
        final g = await gameWith({...cardSeen, 'river-lantern-lanterns': 200, 'river-lantern-news': newsRead},
            size: size, seed: seed);
        g.start();
        expect(g.nightBoat, isTrue);
        g.aim(size.width * const [.1, .3, .5, .7, .9][seed % 5]);
        var frames = 0;
        double? hornY;
        sail(g, 60, () {
          if (seed == 0) draw(g);
          final p = g.nightBoatPos();
          if (p == null) return;
          frames++;
          if (g.houseBlink >= 0) hornY ??= p.dy;
          final hull = Rect.fromCenter(center: p.translate(0, -10), width: 78, height: 48);
          for (final o in g.obs) {
            final r = o.isRect ? Rect.fromLTWH(o.x, o.y, o.w, o.h) : Rect.fromCircle(center: Offset(o.x, o.y), radius: o.r);
            expect(hull.overlaps(r), isFalse, reason: 'seed $seed ${o.kind}');
          }
          for (final l in g.lans) {
            expect(hull.inflate(8).contains(Offset(l.x, l.y)), isFalse, reason: 'seed $seed 등불');
          }
          expect((p - Offset(g.boatX, g.boatY)).distance, greaterThan(52), reason: 'seed $seed 내 배');
        });
        expect(frames, greaterThan(100));
        // 뱃고동은 밤배가 화면에 보일 때 울립니다.
        expect(hornY, inInclusiveRange(40, g.boatY));
        expect(g.store.news, newsMet);
        // 지나간 뒤에는 다시 장애물이 나옵니다.
        sail(g, 75);
        expect(g.obs.length + g.lans.length, greaterThan(0));
      }
    });
  }

  test('한 번 만난 뒤로는 가끔 만난다', () async {
    final g = await gameWith({...cardSeen, 'river-lantern-lanterns': 200, 'river-lantern-news': newsMet});
    var met = 0;
    for (var i = 0; i < 400; i++) {
      g.start();
      if (g.nightBoat) met++;
    }
    expect(met, inInclusiveRange(55, 150));
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('글자 ×$scale: 결과 화면의 소식 → 다음 출발 때 후일담 → 밤배 → 세 번째 편지에서 다시 읽기', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      SharedPreferences.setMockInitialValues({...cardSeen, 'river-lantern-tutorial': true, 'river-lantern-lanterns': 98});
      final store = await Store.open();
      await tester.pumpWidget(RiverApp(store: store));
      await tester.pump(const Duration(milliseconds: 100));
      final g = tester.widget<GameWidget<RiverGame>>(find.byType(GameWidget<RiverGame>)).game!;
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pump();
        await tester.tap(f);
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
      }

      g.start();
      g.untilNext = 1e9;
      finish(g);
      await tester.pump();
      expect(find.text('100개가 되면 나루에 등불길이 생겨요'), findsOneWidget);
      g.start();
      g.untilNext = 1e9;
      collect(g, 2);
      finish(g);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('나루에 등불길이 생겼어요'), findsOneWidget);
      expect(find.text('안부 편지가 왔어요'), findsOneWidget);

      // 메뉴의 편지 칩에도 보입니다.
      g.toMenu();
      await tester.pump();
      await tap(find.text('안부 편지가 왔어요'));
      expect(find.text(nightBoatStory.title), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('뿌뿌, 두 번이요')), findsOneWidget);
      await tap(find.text(nightBoatStory.go));
      expect((g.phase.value, g.nightBoat, g.dockOpening), (Phase.play, true, true));

      g.pause();
      g.toMenu();
      await tester.pump();
      await tap(find.text(thirdLetter.title));
      await tap(find.text('안부 편지 다시 읽기'));
      expect(find.text('출발하기'), findsOneWidget);
      await tap(find.text('접어 두기'));
      expect(find.text('시작하기'), findsOneWidget);
    });
  }
}
