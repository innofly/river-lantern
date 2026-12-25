// 전체 점검에서 찾은 작은 문제들: 뒤로 가기, 소리 기억, 다리와 풍경, 접었다 펴기, 화면 가장자리, 접근성.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fake_async/fake_async.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/art.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/lantern_card.dart';
import 'package:river_lantern/launch.dart';
import 'package:river_lantern/letters.dart';
import 'package:river_lantern/level.dart';
import 'package:river_lantern/main.dart';
import 'package:river_lantern/progress.dart';
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show FakeAmbient, FakeSfx, frames, makeGame, quietGame;

/// 재생기가 모든 요청을 거절하는 상황.
class _Broken extends FakeAmbient {
  @override
  Future<void> resume() async => throw PlatformException(code: 'AndroidAudioError');
  @override
  Future<void> rewind() async => throw TimeoutException('seek');
}

class _BrokenSfx extends FakeSfx {
  @override
  Future<Ambient> openSong(String file) async => _Broken();
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const second = Duration(seconds: 1);

  /// 세 번째 편지를 채우는 중인 저장값.
  const third = <String, Object>{
    'river-lantern-letter1': 5,
    'river-lantern-letter1-reply': true,
    'river-lantern-letter2': 3,
    'river-lantern-letter2-reply': true,
    'river-lantern-reached': 2,
  };
  final festival = sectionStartMeters(2);
  Pattern pattern(String name) => patterns.firstWhere((p) => p.name == name);

  void crash(RiverGame g) {
    g.inv = 0;
    g.obs = [Obstacle.rock(g.boatX, g.boatY, 20, const [(0, 1)])];
    g.update(RiverGame.step);
  }

  Future<RiverGame> open(WidgetTester t,
      {Map<String, Object> saved = const {}, Size size = const Size(390, 844), Sfx? sfx, Art? art}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'river-lantern-tutorial': true, ...saved});
    await t.pumpWidget(RiverApp(key: UniqueKey(), store: await Store.open(), sfx: sfx ?? FakeSfx(muted: true), art: art));
    await t.pump(const Duration(milliseconds: 100));
    return t.widget<GameWidget<RiverGame>>(find.byType(GameWidget<RiverGame>)).game!;
  }

  testWidgets('결과 화면에서 뒤로 가면 앱이 꺼지지 않고 메뉴로 간다', (t) async {
    final g = await open(t);
    final calls = <String>[];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      calls.add(c.method);
      return null;
    });
    addTearDown(() => binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    g.start();
    g.phase.value = Phase.over;
    await t.pump();
    await binding.handlePopRoute();
    await t.pump();
    expect((g.phase.value, calls.contains('SystemNavigator.pop')), (Phase.menu, false));
    await binding.handlePopRoute();
    expect(calls, contains('SystemNavigator.pop'), reason: '메뉴에서는 앱을 나감');
  });

  group('소리', () {
    testWidgets('스피커로 끈 채 앱을 다시 켜도, 켜면 전에 골라 둔 대로 돌아온다', (t) async {
      await open(t, saved: {'river-lantern-music': false}, sfx: null);
      final store = await Store.open();
      await t.pumpWidget(RiverApp(key: UniqueKey(), store: store));
      await t.pump();
      await t.tap(find.bySemanticsLabel('소리 끄기'));
      await t.pump();
      await t.pumpWidget(RiverApp(key: UniqueKey(), store: await Store.open()));
      await t.pump();
      await t.tap(find.bySemanticsLabel('소리 켜기'));
      await t.pump();
      expect((store.music, store.effects), (false, true));
    });

    test('겹쳐 바뀌는 도중 멈췄던 곡이 다시 나올 때 큰 소리로 튀지 않는다', () {
      fakeAsync((a) {
        final s = FakeSfx()..init();
        a.flushMicrotasks();
        a.elapse(second * 4);
        final moon = s.opened[Sfx.songs[0]]!;
        s.setScene(1);
        a.flushMicrotasks();
        a.elapse(const Duration(milliseconds: 500));
        s.pauseAmbient();
        s.resumeAmbient();
        a.elapse(second * 5);
        s.setScene(0);
        a.flushMicrotasks();
        expect((moon.paused, moon.volume), (false, 0.0));
        s.dispose();
      });
    });

    test('재생기가 실패해도 오류가 새지 않고, 다음 기회에 다시 시도한다', () {
      final errors = <Object>[];
      runZonedGuarded(
          () => fakeAsync((a) {
                final s = _BrokenSfx()..init();
                a.flushMicrotasks();
                s.pauseAmbient();
                s.resumeAmbient();
                a.elapse(second * 5);
                s.dispose();
                a.flushMicrotasks();
              }),
          (e, _) => errors.add(e));
      expect(errors, isEmpty);
    });

    test('화면을 닫으면 배경음 재생기도 치운다', () {
      fakeAsync((a) {
        final s = FakeSfx()..init();
        a.flushMicrotasks();
        a.elapse(second);
        s.dispose();
        a.flushMicrotasks();
        expect((s.ambient.disposed, s.opened.values.single.disposed), (true, true));
      });
    });

    test('강물 소리는 반복되는 자리가 드물도록 30초가 넘는다', () {
      final f = File('assets/audio/${Sfx.river}');
      expect(Sfx.files, isNot(contains('river.wav')));
      // 64kbps면 1초에 8,000바이트
      expect(f.lengthSync() / 8000, inInclusiveRange(30, 60));
    });
  });

  group('진행', () {
    test('축제가 끝날 때 앞에 떠 있던 돌다리에도 등을 걸 수 있다', () async {
      final g = await makeGame(saved: third, seed: 3);
      g.start();
      g.inv = 1e9;
      g.untilNext = 1e9;
      g.dist = sectionStartMeters(3) - 4;
      frames(g, 1);
      expect(g.secIdx, 2);
      g.spawnPattern(pattern('돌다리'));
      final d = g.decks.single;
      expect(d.left, isNot(0));
      g.obs = [];
      while (!d.passed) {
        g.untilNext = 1e9;
        g.aim(g.gateLeft);
        g.update(1 / 60);
      }
      expect(g.secIdx, 3, reason: '다음 구간에 들어와서 지남');
      expect((g.lamps.value, g.bridge.value), (d.left, thirdLetter.goal));
    });

    test('세 번째 편지의 첫 다리는 안내 글을 읽을 틈(${bridgeMeters}m)을 두고, 다음 다리와도 간격을 둔다', () async {
      for (var seed = 0; seed < 40; seed++) {
        final g = await makeGame(saved: third, seed: seed);
        g.start();
        g.inv = 1e9;
        g.dist = festival - 6;
        final seen = <Deck>{}, at = <double>[];
        while (g.dist < festival + 120) {
          g.inv = 1e9;
          g.update(1 / 60);
          for (final d in g.decks) {
            if (d.left != 0 && seen.add(d)) at.add(g.dist - festival);
            // 등을 걸지 않게 기둥에 닿은 것으로 둡니다.
            d.touched = true;
          }
        }
        expect(at, isNotEmpty);
        expect(at.first, greaterThanOrEqualTo(bridgeMeters), reason: 'seed $seed');
        for (var i = 1; i < at.length; i++) {
          // 화면 한 장(1/60초) 동안 흐른 만큼은 재는 오차입니다.
            expect(at[i] - at[i - 1], greaterThanOrEqualTo(bridgeGapMeters - .2), reason: 'seed $seed');
        }
      }
    });

    test('플레이 중 화면 높이가 줄어도 다음 패턴이 앞 패턴에 붙지 않는다', () async {
      final g = await makeGame(width: 411, height: 880);
      g.start();
      g.spawnPattern(pattern('통나무 슬라럼'));
      double space() => g.untilNext + g.obs.map((o) => o.y).reduce(math.min);
      final before = space();
      g.onGameResize(Vector2(750, 752));
      expect(space(), closeTo(before, 1e-6));
    });

    test('계속하기 직후 잠깐은 부딪혀도 배를 잃지 않지만, 거듭 멈춰도 늘어나지 않는다', () async {
      final g = await quietGame();
      frames(g, 60);
      g.pause();
      g.resume();
      expect(g.inv, closeTo(1.2, 1e-9));
      frames(g, 90);
      expect(g.inv, 0);
      g.pause();
      g.resume();
      expect(g.inv, 0, reason: '바로 다시 멈춘 경우');
      frames(g, 60 * 12);
      g.pause();
      g.resume();
      expect(g.inv, greaterThan(1));
    });

    test('판이 끝난 뒤 강이 흐르면 별 창문 집과 풍경도 함께 흘러간다', () async {
      final g = await quietGame();
      g.dist = 40;
      g.lives.value = 1;
      crash(g);
      final y = g.housePos()!.dy, flow = g.flow;
      frames(g, 120);
      expect(g.phase.value, Phase.over);
      expect(g.housePos()!.dy - y, closeTo(g.flow - flow, .5));
      frames(g, 60 * 12);
      expect(g.housePos(), isNull);
      g.start();
      g.dist = 40;
      expect(g.housePos()!.dy, closeTo(y, 5), reason: '새 판에서는 제자리');

      g.untilNext = 1e9;
      g.dist = sectionStartMeters(1) + chimeMeters - 2;
      frames(g, 1);
      g.lives.value = 1;
      crash(g);
      final cy = g.chimePos()!.dy, cf = g.flow;
      frames(g, 60);
      expect(g.chimePos()!.dy - cy, closeTo(g.flow - cf, .5));
    });

    test('누르고 있던 방향키는 멈추면 풀린다', () async {
      final g = await quietGame();
      g.keyDir = 1;
      g.pause();
      expect(g.keyDir, 0);
    });
  });

  group('그리기', () {
    Future<ByteData> shot(WidgetTester t, RiverGame g, {Color? under}) async {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      if (under != null) c.drawRect(Rect.fromLTWH(0, 0, g.W, g.H), Paint()..color = under);
      g.render(c);
      final pic = rec.endRecording();
      return (await t.runAsync(() async => (await (await pic.toImage(g.W.toInt(), g.H.toInt())).toByteData())!))!;
    }

    testWidgets('화면이 흔들려도 가장자리에 빈 띠가 드러나지 않는다', (t) async {
      final art = (await t.runAsync(Art.load))!;
      SharedPreferences.setMockInitialValues({});
      final g = RiverGame(await Store.open(), Sfx(muted: true), art: art, seed: 1)..onGameResize(Vector2(390, 700));
      g.start();
      for (var n = 0; n < 6; n++) {
        g.shake = 8;
        final d = await shot(t, g, under: const Color(0xFFFF00FF));
        var bare = 0;
        for (var i = 0; i < d.lengthInBytes; i += 4) {
          if (d.getUint8(i) > 200 && d.getUint8(i + 1) < 60 && d.getUint8(i + 2) > 200) bare++;
        }
        expect(bare, 0);
      }
    });

    testWidgets('펼친 폴더블에서 강물과 강둑 사이에 곧은 경계선이 보이지 않는다', (t) async {
      final art = (await t.runAsync(Art.load))!;
      SharedPreferences.setMockInitialValues({});
      final g = RiverGame(await Store.open(), Sfx(muted: true), art: art, seed: 1)..onGameResize(Vector2(673, 780));
      g.start();
      final d = await shot(t, g);
      final w = g.W.toInt(), h = g.H.toInt();
      final edge = ((g.W - (g.W - 2 * g.bank + 160)) / 2).round();
      expect(edge, greaterThan(10));
      // 오른쪽 경계 자리에는 풀 줄기가 서 있어 색이 원래 달라지므로, 풀이 없는 왼쪽에서 잽니다(양쪽을 같은 식으로 그림).
      int mid(int cx, int ch) => ([for (var y = 0; y < h; y++) d.getUint8((y * w + cx) * 4 + ch)]..sort())[h ~/ 2];
      for (var ch = 0; ch < 3; ch++) {
        expect((mid(edge - 3, ch) - mid(edge + 3, ch)).abs(), lessThan(5), reason: '색 $ch');
      }
    });

    test('세로로 긴 화면과 펼친 폴더블에서는 시작 화면 그림이 폭을 가득 채운다', () {
      for (final s in const [Size(390, 844), Size(673, 841), Size(744, 832), Size(800, 1280), Size(1024, 1366)]) {
        expect(launchSize.width * LaunchScreen.scaleFor(s), greaterThanOrEqualTo(s.width - .01), reason: '$s');
      }
    });

    testWidgets('동작 줄이기를 켜면 부딪혀도 화면을 흔들지 않고 붉은 번쩍임을 줄인다', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final g = await open(t);
      g.start();
      crash(g);
      expect(g.lives.value, 2);
      expect(g.shake, 0);
      expect(g.flash, inInclusiveRange(.1, .4));
    });

    test('강가에서 뜨는 글자가 화면 밖으로 잘리지 않고, 사라지면 글자 자원을 돌려준다', () async {
      final g = await quietGame(width: 360);
      g.boatX = g.boatTx = g.bank + 14;
      g.obs = [Obstacle.rock(g.boatX, g.boatY, 20, const [(0, 1)])];
      g.lives.value = 3;
      // 등불 다섯 개로 '연속 ×2'를 띄웁니다.
      g.obs = [];
      for (var i = 0; i < 5; i++) {
        g.lans = [Lantern(g.boatX, g.boatY, 0)];
        g.update(RiverGame.step);
      }
      expect(g.popups, isNotEmpty);
      final all = [...g.popups];
      for (final p in all) {
        expect(p.x - p.tp.width / 2, greaterThanOrEqualTo(4));
        expect(p.x + p.tp.width / 2, lessThanOrEqualTo(g.W - 4));
      }
      frames(g, 90);
      expect(g.popups, isEmpty);
      expect(all.every((p) => p.tp.debugDisposed), isTrue);
    });
  });

  group('접근성', () {
    test('새 배 이름에 맞는 조사를 붙인다', () {
      expect([for (final b in boatTiers) withObject(b.name)], everyElement(matches(RegExp('배를\$|[^배](을|를)\$'))));
      expect((withObject('촛불배'), withObject('첫 항해'), withObject('달빛')), ('촛불배를', '첫 항해를', '달빛을'));
    });

    testWidgets('누를 수 있는 것은 모두 48px 이상이고 이름이 있다', (t) async {
      final handle = t.ensureSemantics();
      final art = (await t.runAsync(Art.load))!;
      await t.runAsync(() => art.boats(0));
      final g = await open(t, art: art, saved: {'river-lantern-letter1': 5, 'river-lantern-letter1-reply': true});
      Future<void> check(String screen) async {
        await t.pump(const Duration(milliseconds: 100));
        await expectLater(t, meetsGuideline(androidTapTargetGuideline), reason: screen);
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline), reason: screen);
      }

      await check('메뉴');
      g.startLesson();
      await check('튜토리얼');
      g.toMenu();
      g.start();
      await check('플레이');
      g.pause();
      await check('일시정지');
      g.resume();
      g.reward = RunReward(xpBefore: 0, gain: xpForLevel(12));
      g.phase.value = Phase.over;
      await t.pump(second * 3);
      await check('결과');
      g.toMenu();
      await t.pump();
      await t.tap(find.text('편지 한 통이 와 있어요'));
      await check('편지');
      // 화면 낭독기에는 줄바꿈용 특수 문자가 섞이지 않은 문장을 들려줍니다.
      expect(find.semantics.byPredicate((n) => n.label.contains('\u2060')), findsNothing);
      handle.dispose();
    });
  });

  test('엽서를 여러 번 보내도 임시 파일은 하나만 남는다', () async {
    final dir = Directory.systemTemp.createTempSync('river_card');
    addTearDown(() => dir.deleteSync(recursive: true));
    binding.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => dir.path);
    for (final n in [3, 5]) {
      final f = await cardFile(Uint8List(n));
      expect(File(f.path).lengthSync(), n);
    }
    expect(dir.listSync(recursive: true).whereType<File>(), hasLength(1));
  });
}
