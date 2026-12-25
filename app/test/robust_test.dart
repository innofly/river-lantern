// 전체 점검에서 찾은 문제가 다시 생기지 않는지: 기록 저장, 멈춤, 작은 화면, 하단 버튼 줄, 소리 복구, 시작 실패.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/art.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/launch.dart';
import 'package:river_lantern/level.dart';
import 'package:river_lantern/main.dart';
import 'package:river_lantern/progress.dart';
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show FakeSfx, frames, makeGame, quietGame;

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final (family, file) in [('Jua', 'Jua-Regular.ttf'), ('GowunDodum', 'GowunDodum-Regular.ttf')]) {
      final bytes = File('assets/fonts/$file').readAsBytesSync();
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  /// 배 자리에 바위를 놓아 부딪힙니다.
  void crash(RiverGame g) {
    g.inv = 0;
    g.obs.add(Obstacle.rock(g.boatX, g.boatY, 24, const []));
    g.update(RiverGame.step);
  }

  Future<RiverGame> open(WidgetTester t, Size size, {double top = 0, double bottom = 0, FakeSfx? sfx}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.view.padding = t.view.viewPadding = FakeViewPadding(top: top, bottom: bottom);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'river-lantern-tutorial': true, 'river-lantern-best': 100});
    await t.pumpWidget(RiverApp(store: await Store.open(), sfx: sfx ?? FakeSfx(muted: true)));
    await t.pump(const Duration(milliseconds: 100));
    return t.widget<GameWidget<RiverGame>>(find.byType(GameWidget<RiverGame>)).game!;
  }

  Future<void> go(WidgetTester t, List<AppLifecycleState> states) async {
    for (final s in states) {
      binding.handleAppLifecycleStateChanged(s);
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  const away = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
  const back = [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed];

  group('기록', () {
    test('마지막 배를 잃는 순간 최고 기록과 경험치가 저장되고, 결과 화면에서 두 번 쌓이지 않는다', () async {
      final g = await quietGame();
      g.dist = 400;
      frames(g, 2);
      g.lives.value = 1;
      g.dist = 400.999; // 부딪히는 순간에 점수가 1 오릅니다.
      crash(g);
      expect(g.phase.value, Phase.crash);
      expect(g.score.value, 401);
      final s = g.score.value;
      expect(s, greaterThan(0));
      expect((g.store.best('normal'), g.store.xp), (s, s));
      frames(g, 90);
      expect((g.phase.value, g.newBest, g.best.value), (Phase.over, true, s));
      expect((g.store.best('normal'), g.store.xp, g.reward?.gain), (s, s, s));
    });

    test('편지 연습은 부딪혀 끝나도 기록하지 않는다', () async {
      final g = await makeGame();
      g.start(practiceOf: 1);
      g.untilNext = 1e9;
      frames(g, 2);
      g.lives.value = 1;
      crash(g);
      frames(g, 90);
      expect((g.phase.value, g.store.best('normal'), g.store.xp), (Phase.over, 0, 0));
    });
  });

  group('멈춤', () {
    testWidgets('일시정지 화면에서 메뉴로 나갈 수 있다', (t) async {
      final g = await open(t, const Size(390, 844));
      g.start();
      g.pause();
      await t.pump();
      await t.tap(find.text('메뉴로'));
      await t.pump();
      expect(g.phase.value, Phase.menu);
    });

    test('부딪힌 직후 멈춰도 화면이 떨리거나 붉게 남지 않는다', () async {
      final g = await quietGame();
      crash(g);
      expect(g.shake, greaterThan(0));
      g.pause();
      expect((g.shake, g.flash), (0.0, 0.0));
    });

    testWidgets('멈춘 동안에는 화면을 새로 그리지 않고, 계속하거나 메뉴로 가면 다시 흐른다', (t) async {
      final g = await open(t, const Size(390, 844));
      Future<bool> flows() async {
        final before = g.t;
        await t.pump(const Duration(milliseconds: 50));
        await t.pump(const Duration(milliseconds: 50));
        return g.t > before;
      }

      g.start();
      expect(await flows(), isTrue);
      g.pause();
      await t.pumpAndSettle();
      expect(binding.hasScheduledFrame, isFalse);
      // 멈춘 채 앱을 내렸다 돌아와도 그대로 멈춰 있습니다.
      await go(t, away);
      await go(t, back);
      await t.pumpAndSettle();
      expect((binding.hasScheduledFrame, g.phase.value), (false, Phase.pause));
      g.resume();
      await t.pump();
      expect(await flows(), isTrue);
      // 플레이 중에 내렸다 돌아오면 일시정지되어 있고, 메뉴로 가면 강이 흐릅니다.
      await go(t, away);
      await go(t, back);
      expect(g.phase.value, Phase.pause);
      g.toMenu();
      await t.pump();
      expect(await flows(), isTrue);
      // 메뉴에서 내렸다 돌아와도 흐릅니다.
      await go(t, away);
      await go(t, back);
      expect(await flows(), isTrue);
    });

    testWidgets('엽서 화면을 보는 동안 뒤의 강은 쉬고, 닫으면 다시 흐른다', (t) async {
      final g = await open(t, const Size(390, 844));
      await t.tap(find.text('등불 엽서'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      final at = g.t;
      await t.pump(const Duration(seconds: 1));
      expect(g.t, at);
      t.state<NavigatorState>(find.byType(Navigator)).pop();
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 100));
      expect(g.t, greaterThan(at));
      await t.pump(const Duration(seconds: 1));
    });
  });

  group('화면', () {
    for (final (name, size, top, bottom) in [
      ('iPhone SE', const Size(375, 667), 20.0, 0.0),
      ('iPhone 14 Pro', const Size(393, 852), 59.0, 34.0),
      ('안드로이드 작은 폰(버튼 줄)', const Size(360, 640), 24.0, 48.0),
      ('갤럭시 S24(버튼 줄)', const Size(360, 780), 24.0, 48.0),
      ('갤럭시 Z 폴드 펼침', const Size(673, 841), 24.0, 48.0),
      ('폴드 가로', const Size(841, 673), 24.0, 24.0),
      ('태블릿 가로', const Size(1180, 820), 24.0, 20.0),
    ]) {
      testWidgets('$name: 시작하기와 다시 하기가 내리지 않아도 보이고, 맨 아래 버튼이 시스템 영역에 가리지 않는다', (t) async {
        final g = await open(t, size, top: top, bottom: bottom);
        final limit = size.height - bottom;
        void clear(String label) {
          expect(find.text(label).hitTestable(), findsOneWidget, reason: label);
          expect(t.getRect(find.text(label)).bottom, lessThanOrEqualTo(limit - 8), reason: label);
        }

        clear('시작하기');
        clear('설정');
        clear('보통');
        if (name.startsWith('iPhone')) {
          final scroll = find.ancestor(of: find.text('보통'), matching: find.byType(Scrollable)).first;
          expect(t.state<ScrollableState>(scroll).position.maxScrollExtent, 0, reason: '메뉴가 잘리지 않고 한 화면에 들어옴');
        }
        await t.tap(find.text('편지 한 통이 와 있어요'));
        await t.pump();
        await t.ensureVisible(find.text('접어 두기'));
        await t.pump();
        clear('접어 두기');
        await t.tap(find.text('접어 두기'));
        g.start();
        g.dist = 300;
        g.reward = RunReward(xpBefore: 0, gain: xpForLevel(12));
        g.phase.value = Phase.over;
        await t.pump(const Duration(seconds: 2));
        await t.pump(const Duration(seconds: 2));
        clear('다시 하기');
        clear('난이도 바꾸기');
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('떠 있던 다리는 다음 구간으로 넘어가도 모양이 바뀌지 않는다', (t) async {
      final art = (await t.runAsync(Art.load))!;
      SharedPreferences.setMockInitialValues({});
      final g = RiverGame(await Store.open(), Sfx(muted: true), art: art, seed: 1)..onGameResize(Vector2(390, 760));
      Future<int> redness() async {
        final rec = ui.PictureRecorder();
        g.render(Canvas(rec));
        final data = await t.runAsync(() async => (await (await rec.endRecording().toImage(390, 760)).toByteData())!);
        final d = g.decks.single;
        var sum = 0;
        for (var x = 100; x < 290; x += 5) {
          final i = ((d.y + d.h / 2).round() * 390 + x) * 4;
          sum += data!.getUint8(i) - data.getUint8(i + 2);
        }
        return sum ~/ 38;
      }

      final festival = sectionStartMeters(2);
      g.start();
      g.untilNext = 1e9;
      g.dist = festival - .5;
      frames(g, 1);
      expect(g.secIdx, 1);
      g.spawnPattern(patterns.firstWhere((p) => p.name == '돌다리'));
      g.obs.clear();
      g.lans.clear();
      g.decks.single.y = 300;
      final stone = await redness();
      while (g.secIdx == 1) {
        g.update(RiverGame.step);
      }
      expect(await redness(), closeTo(stone, 12));
      // 축제에서 새로 나온 다리는 붉은 나무다리입니다.
      g.decks.clear();
      g.spawnPattern(patterns.firstWhere((p) => p.name == '돌다리'));
      g.decks.single.y = 300;
      expect(await redness(), greaterThan(stone + 25));
    });

    test('태블릿과 폴더블에서도 세로로 고정하도록 선언한다', () {
      expect(File('android/app/src/main/AndroidManifest.xml').readAsStringSync(), contains('android:appCategory="game"'));
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(plist, isNot(contains('Landscape')));
      expect(plist, matches(RegExp(r'<key>UIRequiresFullScreen</key>\s*<true/>')));
    });
  });

  group('소리', () {
    testWidgets('메뉴에서 전화나 시리가 소리를 끊어도 돌아오면 다시 난다', (t) async {
      final sfx = FakeSfx();
      await open(t, const Size(390, 844), sfx: sfx);
      await t.pump(const Duration(seconds: 4));
      final music = sfx.opened[Sfx.songs[0]]!;
      expect((music.paused, sfx.ambient.paused), (false, false));
      // 시스템이 앱에 알리지 않고 재생기를 멈춘 상황
      music.paused = sfx.ambient.paused = true;
      await go(t, [AppLifecycleState.inactive, AppLifecycleState.resumed]);
      expect((music.paused, sfx.ambient.paused), (false, false));
    });

    testWidgets('앱을 내리면 메뉴의 소리가 멈추고, 플레이 중에 내렸다 돌아오면 계속하기 전까지 조용하다', (t) async {
      final sfx = FakeSfx();
      final g = await open(t, const Size(390, 844), sfx: sfx);
      await t.pump(const Duration(seconds: 4));
      final music = sfx.opened[Sfx.songs[0]]!;
      (bool, bool) quiet() => (music.paused, sfx.ambient.paused);
      await go(t, away);
      expect(quiet(), (true, true));
      await go(t, back);
      expect(quiet(), (false, false));
      g.start();
      await go(t, away);
      await go(t, back);
      expect(quiet(), (true, true));
      g.resume();
      expect(quiet(), (false, false));
    });

    testWidgets('재생 위치를 매 프레임 묻지 않는다', (t) async {
      final dir = Directory.systemTemp.createTempSync('river_audio');
      final m = binding.defaultBinaryMessenger;
      var created = 0, asked = 0;
      MethodChannel ch(String n) => MethodChannel(n);
      void event(String id, Map<String, Object> e) => m.handlePlatformMessage(
          'xyz.luan/audioplayers/events/$id', const StandardMethodCodec().encodeSuccessEnvelope(e), (_) {});
      m.setMockMethodCallHandler(ch('xyz.luan/audioplayers.global'), (_) async => 1);
      m.setMockMethodCallHandler(ch('xyz.luan/audioplayers.global/events'), (_) async => null);
      m.setMockMethodCallHandler(ch('plugins.flutter.io/path_provider'), (_) async => dir.path);
      m.setMockMethodCallHandler(ch('xyz.luan/audioplayers'), (c) async {
        final id = (c.arguments as Map)['playerId'] as String;
        switch (c.method) {
          case 'create':
            created++;
            m.setMockMethodCallHandler(ch('xyz.luan/audioplayers/events/$id'), (_) async => null);
          case 'getCurrentPosition':
            asked++;
            return null;
          case 'setSourceUrl':
            scheduleMicrotask(() => event(id, {'event': 'audio.onPrepared', 'value': true}));
          case 'seek':
            scheduleMicrotask(() => event(id, {'event': 'audio.onSeekComplete'}));
        }
        return 1;
      });
      final s = Sfx();
      Future<void> until(int n) => t.runAsync(() async {
            for (var i = 0; i < 100 && created < n; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 50));
            }
            await Future<void>.delayed(const Duration(milliseconds: 300));
          });
      await t.runAsync(() async => unawaited(s.init()));
      await until(2);
      for (var i = 0; i < 5; i++) {
        s.play('coin$i.wav');
      }
      await until(7);
      expect(created, 7, reason: '강물, 음악, 효과음 다섯');
      asked = 0;
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      expect(asked, 0);
      s.dispose();
      await t.pump(const Duration(seconds: 6));
      dir.deleteSync(recursive: true);
    });
  });

  testWidgets('저장 기록을 읽지 못하면 알려 주고, 누르면 다시 시도한다', (t) async {
    var tries = 0;
    await t.pumpWidget(LaunchGate(
      load: () async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        if (++tries < 3) throw Exception('읽기 실패');
        return const Text('게임', textDirection: TextDirection.ltr);
      },
    ));
    // 준비 전에 눌러 두었어도 실패하면 안내를 보여 줍니다.
    await t.tap(find.byType(LaunchScreen));
    await t.pump(const Duration(milliseconds: 200));
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('다시 시도'), findsOneWidget);
    await t.tap(find.byType(LaunchScreen));
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(seconds: 1));
    expect((tries, find.textContaining('다시 시도').evaluate().length), (2, 1));
    await t.tap(find.byType(LaunchScreen));
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byType(LaunchScreen));
    await t.pump();
    expect((tries, find.text('게임').evaluate().length), (3, 1));
    await t.pumpAndSettle();
  });

  test('어려움에서도 1초에 700px로 움직이면 늘 빠져나갈 길이 있다', () async {
    // 배가 있을 수 있는 자리들을 따라가며, 모든 자리가 막히는 순간이 없는지 봅니다.
    const cells = 60, reach = 700 / 120;
    final g = await makeGame(seed: 0, height: 760);
    g.setDiff('hard');
    g.start();
    final lo = g.bank + 22, step = (g.W - 2 * lo) / (cells - 1);
    var open = List.filled(cells, true);
    var carry = 0.0;
    while (g.dist < 2400) {
      g.inv = 1e9;
      g.pickups = [];
      g.boatX = g.boatTx = lo;
      g.update(1 / 120);
      carry += reach / step;
      final m = carry.floor();
      carry -= m;
      open = [
        for (var a = 0; a < cells; a++)
          [for (var b = math.max(0, a - m); b <= math.min(cells - 1, a + m); b++) open[b]].contains(true) &&
              !g.obs.any((o) =>
                  (o.y - g.boatY).abs() < 80 && g.gapTo(o, lo + step * a, g.boatY - 2) < (o.kind == Kind.whirl ? 8 : 1)),
      ];
      expect(open, contains(true), reason: '${g.dist.round()}m ${g.lastPattern}');
    }
  });
}
