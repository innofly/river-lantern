// 첫 실행 튜토리얼과 모은 등불 수 저장.
import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/items.dart';
import 'package:river_lantern/letters.dart';
import 'package:river_lantern/main.dart';
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:river_lantern/tutorial.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<RiverGame> gameWith([Map<String, Object> saved = const {}, Size size = const Size(390, 660)]) async {
  SharedPreferences.setMockInitialValues(saved);
  final store = await Store.open();
  final game = RiverGame(store, Sfx(muted: true), firstLesson: store.needsTutorial);
  game.onGameResize(Vector2(size.width, size.height));
  return game;
}

/// [until]이 될 때까지 진행합니다. 매 프레임 [drive]로 배를 움직입니다. 걸린 시간(초)을 돌려줍니다.
double run(RiverGame g, bool Function() until, {void Function()? drive, double limit = 60}) {
  var t = 0.0;
  while (!until() && t < limit) {
    drive?.call();
    g.update(1 / 60);
    t += 1 / 60;
  }
  expect(until(), isTrue, reason: '$limit초 안에 끝나지 않음');
  return t;
}

/// 배우는 사람처럼 움직입니다: 좌우로 가 보고, 가장 가까운 등불로 가고, 바위는 옆으로 피합니다.
void follow(RiverGame g) {
  final l = g.lesson;
  if (l == null) return;
  switch (l.step) {
    case LessonStep.move:
      g.aim(l.left ? g.W : 0);
    case LessonStep.lantern:
      if (g.lans.isNotEmpty) g.aim(g.lans.reduce((a, b) => a.y > b.y ? a : b).x);
    case LessonStep.rock:
      if (g.obs.isNotEmpty) g.aim(g.obs.first.x < g.W / 2 ? g.W * .8 : g.W * .2);
    case LessonStep.whirl:
      if (g.obs.isNotEmpty) g.aim(g.obs.last.x);
    case LessonStep.stone || LessonStep.leaf:
      if (g.pickups.isNotEmpty) g.aim(g.pickups.first.x);
  }
}

void collect(RiverGame g, int n) {
  for (var i = 0; i < n; i++) {
    g.lans = [Lantern(g.boatX, g.boatY - 2, 0)];
    g.update(1 / 60);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('처음 켠 사람에게만 저절로 시작한다', () async {
    expect((await gameWith()).lessonWaiting, isTrue);
    for (final saved in <Map<String, Object>>[
      {'river-lantern-tutorial': true},
      {'river-lantern-xp': 10},
      {'river-lantern-best-easy': 50},
      {'river-lantern-letter1': 1},
    ]) {
      expect((await gameWith(saved)).lessonWaiting, isFalse, reason: '$saved');
    }
  });

  for (final size in const [Size(344, 780), Size(375, 560), Size(390, 760), Size(800, 1180)]) {
    test('$size: 끌기 → 등불 → 바위 → 소용돌이 → 돌 → 연잎을 차례로 해내면 40초 안에 끝나고 기록에 남지 않는다', () async {
      final g = await gameWith({}, size);
      final seen = <LessonStep>{};
      final sec = run(g, () => g.phase.value == Phase.over, drive: () {
        follow(g);
        if (g.lesson case final l?) seen.add(l.step);
      });
      expect(seen, LessonStep.values.toSet());
      expect(sec, lessThan(40));
      expect(g.lesson, isNotNull);
      expect(g.store.tutorialDone, isTrue);
      expect((g.score.value, g.dist, g.xp, g.stars.value, g.lanterns, g.store.lanterns), (0, 0, 0, 0, 0, 0));
      expect(g.reward, isNull);
      // 이어서 출발하면 보통 판입니다.
      g.start();
      expect(g.lesson, isNull);
      expect(g.runLetter, 0);
      g.update(1 / 60);
      expect(g.dist, greaterThan(0));
    });
  }

  test('가만히 있으면 넘어가지 않고, 놓친 등불은 다시 나온다', () async {
    final g = await gameWith();
    for (var i = 0; i < 600; i++) {
      g.update(1 / 60);
    }
    expect((g.lesson!.step, g.lesson!.count), (LessonStep.move, 0));
    run(g, () => g.lesson?.step == LessonStep.lantern, drive: () => follow(g));
    // 등불을 일부러 피합니다.
    var spawned = 0;
    var before = <Lantern>{};
    for (var i = 0; i < 60 * 20; i++) {
      if (g.lans.isNotEmpty) g.aim(g.lans.reduce((a, b) => a.y > b.y ? a : b).x < g.W / 2 ? g.W : 0);
      g.update(1 / 60);
      spawned += g.lans.where((l) => !before.contains(l)).length;
      before = g.lans.toSet();
      expect(g.lans.length + g.lesson!.count, lessThanOrEqualTo(3));
      if (g.lesson!.step != LessonStep.lantern) break;
    }
    expect(spawned, greaterThan(3));
    run(g, () => g.phase.value == Phase.over, drive: () => follow(g));
  });

  test('바위에 여러 번 부딪혀도 배를 잃지 않고, 두 번 피할 때까지 다시 나온다', () async {
    final g = await gameWith();
    run(g, () => g.lesson?.step == LessonStep.rock, drive: () => follow(g));
    var hits = 0;
    for (var i = 0; i < 60 * 25; i++) {
      final flash = g.flash;
      g.update(1 / 60); // 가만히 있으면 배 쪽으로 내려온 바위에 부딪힙니다.
      if (g.flash > flash) hits++;
    }
    expect(hits, greaterThanOrEqualTo(4));
    expect((g.lives.value, g.lesson!.count, g.phase.value), (maxLives, 0, Phase.play));
    run(g, () => g.phase.value == Phase.over, drive: () => follow(g));
  });

  test('소용돌이 단계: 배가 있는 자리로 내려와 돌다 튕겨 나오면 넘어가고, 피하면 다시 나온다', () async {
    final g = await gameWith();
    run(g, () => g.lesson?.step == LessonStep.whirl, drive: () => follow(g));
    // 일부러 피합니다.
    final seen = <Obstacle>{};
    for (var i = 0; i < 60 * 12; i++) {
      if (g.obs.isNotEmpty) g.aim(g.obs.last.x < g.W / 2 ? g.W : 0);
      g.update(1 / 60);
      seen.addAll(g.obs.where((o) => o.y < g.boatY)); // 화면 아래에 남은 앞 단계의 바위는 빼고 봅니다.
      expect((g.obs.where((o) => o.y < g.boatY).length <= 1, g.spin), (true, null));
    }
    expect(seen.length, greaterThan(1));
    expect(seen.every((o) => o.kind == Kind.whirl), isTrue);
    expect(g.lesson!.count, 0);
    // 이번에는 가만히 둡니다. 새 소용돌이가 배 쪽으로 내려와 빨아들입니다.
    run(g, () => g.spin != null, limit: 12);
    expect(g.lesson!.count, 0);
    run(g, () => g.spin == null, limit: 3);
    expect((g.lesson!.count, g.lives.value, g.lesson!.step), (1, maxLives, LessonStep.whirl));
    run(g, () => g.lesson?.step == LessonStep.stone, limit: 3);
  });

  test('돌 단계: 주운 돌이 앞의 통나무를 치워야 넘어가고, 놓치면 다시 나온다', () async {
    final g = await gameWith();
    run(g, () => g.lesson?.step == LessonStep.stone, drive: () => follow(g));
    // 일부러 피합니다. 통나무에 부딪혀도 배를 잃지 않습니다.
    final seen = <Pickup>{};
    for (var i = 0; i < 60 * 12; i++) {
      if (g.pickups.isNotEmpty) g.aim(g.pickups.first.x < g.W / 2 ? g.W : 0);
      g.update(1 / 60);
      seen.addAll(g.pickups);
      expect(g.pickups.length, lessThanOrEqualTo(1));
    }
    expect(seen.length, greaterThan(1));
    expect(seen.every((k) => k.kind == PickupKind.stone), isTrue);
    expect((g.lesson!.step, g.lesson!.count, g.lives.value), (LessonStep.stone, 0, maxLives));
    // 가장자리로 스치듯 주워도 통나무를 맞힙니다.
    run(g, () => g.lesson!.count == 1, drive: () {
      if (g.pickups.isNotEmpty) g.aim(g.pickups.first.x + pickupReach - 4);
    }, limit: 12);
    run(g, () => g.lesson?.step == LessonStep.leaf);
  });

  test('연잎 단계: 주우면 피할 수 없는 통나무가 오고, 연잎이 막아 주면 끝난다', () async {
    final g = await gameWith();
    run(g, () => g.lesson?.step == LessonStep.leaf, drive: () => follow(g));
    run(g, () => g.leaf, drive: () => follow(g));
    expect(g.lesson!.count, 1);
    var x = 0.0;
    final flash = g.flash;
    run(g, () => g.lesson!.count == 2, drive: () => g.aim(x = x == 0 ? g.W : 0), limit: 8);
    expect((g.leaf, g.lives.value, g.flash <= flash), (false, maxLives, true));
    run(g, () => g.phase.value == Phase.over, limit: 3);
  });

  test('튜토리얼에서 주워 봐도 본 게임에서 처음 만날 때 이름이 보인다', () async {
    final g = await gameWith();
    run(g, () => g.phase.value == Phase.over, drive: () => follow(g));
    expect((g.labelFor(PickupKind.stone), g.labelFor(PickupKind.leaf)), ('물수제비 돌', '연잎'));
    expect((g.leaf, g.pickups.length, g.stones.length, g.obs.length), (false, 0, 0, 0));
  });

  test('건너뛰거나 메뉴로 가면 다시 저절로 나오지 않고, 메뉴에서 다시 할 수 있다', () async {
    final g = await gameWith();
    g.update(1 / 60);
    expect(g.phase.value, Phase.play);
    g.skipLesson();
    expect((g.phase.value, g.lesson, g.store.needsTutorial), (Phase.menu, null, false));
    g.startLesson();
    expect(g.lesson, isNotNull);
    run(g, () => g.phase.value == Phase.over, drive: () => follow(g));
  });

  testWidgets('첫 화면은 메뉴가 아니라 튜토리얼이고, 마치면 첫 편지로 이어진다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await Store.open();
    await tester.pumpWidget(RiverApp(store: store, firstLesson: store.needsTutorial));
    expect(find.text('시작하기'), findsNothing);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('시작하기'), findsNothing);
    expect(find.text(LessonStep.move.title), findsOneWidget);
    final g = tester.widget<GameWidget<RiverGame>>(find.byType(GameWidget<RiverGame>)).game!;

    // 손가락으로 실제로 끌어 봅니다. 안내 글 위에서 끌어도 움직입니다.
    final box = tester.getRect(find.byType(GameWidget<RiverGame>));
    final finger = await tester.startGesture(tester.getCenter(find.text(LessonStep.move.title)));
    for (final x in [box.left + 5, box.right - 5]) {
      await finger.moveTo(Offset(x, box.top + 100));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
    }
    await finger.up();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    expect(find.text(LessonStep.lantern.title), findsOneWidget);

    run(g, () => g.phase.value == Phase.over, drive: () => follow(g));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('떠날 준비가 됐어요'), findsOneWidget);
    expect(find.text(keepAll('소용돌이에 돌면 연속이 끊겨요')), findsOneWidget);
    await tester.ensureVisible(find.text('편지 읽기'));
    await tester.tap(find.text('편지 읽기'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(firstLetter.title), findsOneWidget);
    await tester.ensureVisible(find.text('출발하기'));
    await tester.tap(find.text('출발하기'));
    await tester.pump(const Duration(milliseconds: 100));
    expect((g.phase.value, g.lesson, g.runLetter), (Phase.play, null, 0));
  });

  testWidgets('건너뛰기를 누르면 메뉴가 나온다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await Store.open();
    await tester.pumpWidget(RiverApp(store: store, firstLesson: true));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('건너뛰기'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('시작하기'), findsOneWidget);
    expect(find.text('건너뛰기'), findsNothing);
    expect(store.tutorialDone, isTrue);
  });

  test('모은 등불 수는 판마다 쌓이고, 부딪힐 때와 멈출 때 저장된다', () async {
    final g = await gameWith({'river-lantern-tutorial': true, 'river-lantern-lanterns': 95});
    g.start();
    g.untilNext = 1e9;
    collect(g, 7);
    expect(g.lanterns, 102);
    g.pause(); // 앱이 뒤로 가도 이 길을 지납니다.
    expect(g.store.lanterns, 102);
    g.toMenu(); // 그만둔 판도 남습니다.
    g.start();
    g.untilNext = 1e9;
    collect(g, 3);
    for (var i = 0; i < maxLives; i++) {
      g.inv = 0;
      g.obs = [Obstacle.rock(g.boatX, g.boatY, 20, const [])];
      g.update(1 / 60);
    }
    expect(g.phase.value, Phase.crash);
    expect(g.store.lanterns, 105);
    // 앱을 다시 켜도 이어집니다.
    expect(RiverGame(g.store, Sfx(muted: true)).lanterns, 105);
  });

  test('편지 연습에서 모은 등불은 넣지 않는다', () async {
    final g = await gameWith({
      'river-lantern-letter1': 5,
      'river-lantern-letter1-reply': true,
      'river-lantern-reached': 1,
    });
    g.startPractice();
    expect(g.practice, 1);
    g.untilNext = 1e9;
    collect(g, 4);
    g.pause();
    expect((g.got, g.lanterns, g.store.lanterns), (4, 0, 0));
  });

  test('쉼표 넣기', () {
    expect([0, 999, 1000, 12345, 1234567].map(withCommas), ['0', '999', '1,000', '12,345', '1,234,567']);
  });
}
