// 배경음악(구간 전환, 일시정지, 백그라운드), 소리 설정, 진동.
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flame/game.dart' show Vector2;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Switch;
import 'package:river_lantern/game.dart';
import 'package:river_lantern/haptics.dart';
import 'package:river_lantern/main.dart';
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:river_lantern/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show FakeAmbient, FakeSfx;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void run(void Function(FakeAsync a, FakeSfx s) body, {FakeSfx? sfx}) => fakeAsync((a) {
        final s = sfx ?? FakeSfx();
        s.init();
        a.flushMicrotasks();
        body(a, s);
        s.dispose();
        a.elapse(const Duration(seconds: 6));
        expect(a.pendingTimers, isEmpty);
      });
  FakeAmbient song(FakeSfx s, ThemeId id) => s.opened[Sfx.songs[id.index]]!;
  const second = Duration(seconds: 1);

  test('음악 파일이 구간마다 있고 앱에 들어간다', () {
    expect(Sfx.songs.length, ThemeId.values.length);
    for (final t in ThemeId.values) {
      expect(Sfx.songs[t.index], contains(t.name));
      expect(File('assets/audio/${Sfx.songs[t.index]}').lengthSync(), inInclusiveRange(200000, 900000));
    }
    expect(File('pubspec.yaml').readAsStringSync(), contains('- assets/audio/music/'));
  });

  test('처음에는 조용히 커지고, 구간이 바뀌면 두 곡이 겹쳐 바뀐 뒤 앞 곡은 멈춘다', () {
    run((a, s) {
      final moon = song(s, ThemeId.moonlight);
      expect(s.opened.length, 1, reason: '필요한 곡만 읽음');
      expect((moon.paused, moon.volume), (false, -1.0));
      a.elapse(second);
      final mid = moon.volume;
      a.elapse(second * 3);
      expect(moon.volume, greaterThan(mid));
      final full = moon.volume;

      s.setScene(ThemeId.hanji.index);
      a.flushMicrotasks();
      final lotus = song(s, ThemeId.hanji);
      a.elapse(const Duration(milliseconds: 1500));
      expect(moon.volume, closeTo(full / 2, .02));
      expect(lotus.volume, closeTo(full / 2, .02));
      expect((moon.paused, lotus.paused), (false, false));
      a.elapse(second * 2);
      expect((moon.paused, lotus.paused, lotus.volume), (true, false, full));

      // 돌아오면 처음부터 다시 들려 줍니다.
      final n = moon.rewinds;
      s.setScene(ThemeId.moonlight.index);
      a.elapse(second * 4);
      expect((moon.rewinds, moon.paused, lotus.paused, s.opened.length), (n + 1, false, true, 2));
    });
  });

  test('일시정지하면 바로 멈추고, 계속하면 그 자리에서 이어진다', () {
    run((a, s) {
      a.elapse(second * 4);
      final moon = song(s, ThemeId.moonlight), n = moon.rewinds;
      s.pauseAmbient();
      expect((moon.paused, s.ambient.paused), (true, true));
      s.resumeAmbient();
      expect((moon.paused, s.ambient.paused, moon.rewinds), (false, false, n));
    });
  });

  test('겹쳐 바뀌는 도중에 멈춰도 앞 곡이 다시 나오지 않는다', () {
    run((a, s) {
      a.elapse(second * 4);
      s.setScene(1);
      a.elapse(second);
      s.pauseAmbient();
      a.elapse(second);
      s.resumeAmbient();
      a.elapse(second * 4);
      expect(song(s, ThemeId.moonlight).paused, isTrue);
      expect(song(s, ThemeId.hanji).paused, isFalse);
    });
  });

  test('앱이 화면에서 사라지면 메뉴에서도 모두 멈추고, 일시정지 중이었다면 돌아와도 조용하다', () {
    run((a, s) {
      a.elapse(second * 4);
      final moon = song(s, ThemeId.moonlight);
      s.setHidden(true);
      expect((moon.paused, s.ambient.paused), (true, true));
      s.setHidden(false);
      expect((moon.paused, s.ambient.paused), (false, false));
      s.pauseAmbient();
      s.setHidden(true);
      s.setHidden(false);
      expect((moon.paused, s.ambient.paused), (true, true));
    });
  });

  test('배경음을 끄고 시작하면 음악을 읽지도 않고, 켜면 나온다', () {
    run(sfx: FakeSfx(music: false), (a, s) {
      a.elapse(second);
      expect((s.opened.isEmpty, s.ambient.volume, s.muted), (true, 0.0, false));
      s.setMusic(true);
      a.elapse(second * 4);
      expect(song(s, ThemeId.moonlight).paused, isFalse);
      expect(s.ambient.volume, greaterThan(0));
      s.setMusic(false);
      expect((song(s, ThemeId.moonlight).paused, s.ambient.volume), (true, 0.0));
    });
  });

  test('음악을 못 읽어도 강물 소리는 나고, 다음에 다시 읽는다', () {
    run(sfx: FakeSfx()..songFailures = 1, (a, s) {
      a.elapse(second);
      expect((s.opened.isEmpty, s.ambient.paused), (true, false));
      s.pauseAmbient();
      s.resumeAmbient();
      a.elapse(second);
      expect(s.opened.length, 1);
    });
  });

  test('스피커 버튼은 모두 끄고, 다시 누르면 전에 골라 둔 대로 켠다', () {
    final s = Sfx(music: false, effects: true);
    s.setMuted(true);
    expect((s.music, s.effects, s.muted), (false, false, true));
    s.setMuted(false);
    expect((s.music, s.effects), (false, true));
    final all = Sfx(muted: true)..setMuted(false);
    expect((all.music, all.effects), (true, true));
  });

  test('예전에 소리를 꺼 둔 사람은 업데이트 뒤에도 조용하다', () async {
    SharedPreferences.setMockInitialValues({'river-lantern-best-mute': true});
    final store = await Store.open();
    expect((store.music, store.effects, store.haptics), (false, false, true));
    store.music = true;
    expect((store.music, store.effects), (true, false));
  });

  group('진동', () {
    final calls = <String>[];
    setUp(() {
      calls.clear();
      Haptics.on = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'HapticFeedback.vibrate') calls.add('${c.arguments}'.split('.').last);
        return null;
      });
    });
    tearDown(() {
      Haptics.on = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    test('뱃고동은 두 번 울리고, 설정에서 끄면 울리지 않는다', () async {
      for (final on in [true, false]) {
        Haptics.on = on;
        SharedPreferences.setMockInitialValues({
          'river-lantern-tutorial': true,
          'river-lantern-letter1': 5,
          'river-lantern-letter1-reply': true,
        });
        final g = RiverGame(await Store.open(), Sfx(muted: true), seed: 1)..onGameResize(Vector2(390, 760));
        g.start();
        g.untilNext = 1e9;
        calls.clear();
        while (g.dist < 60) {
          g.update(1 / 60);
        }
        expect(calls, on ? ['lightImpact', 'lightImpact'] : isEmpty);
      }
    });

    testWidgets('메뉴의 소리 설정에서 셋을 따로 끄고 켜며, 저장된다', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'river-lantern-tutorial': true});
      final store = await Store.open();
      await tester.pumpWidget(RiverApp(store: store));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.ensureVisible(find.text('소리 설정'));
      await tester.tap(find.text('소리 설정'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      List<bool> shown() => [for (final s in tester.widgetList<Switch>(find.byType(Switch))) s.value];
      expect(shown(), [true, true, true]);
      await tester.tap(find.text('배경음'));
      await tester.pump();
      expect(shown(), [false, true, true]);
      expect((store.music, store.effects), (false, true));
      calls.clear();
      await tester.tap(find.byType(Switch).last);
      await tester.pump();
      expect((store.haptics, Haptics.on, calls.isEmpty), (false, false, true));
      await tester.tap(find.byType(Switch).last);
      await tester.pump();
      expect((store.haptics, calls.length), (true, 1), reason: '켜면 한 번 울려 확인시켜 줌');
      await tester.tap(find.text('닫기'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // 스피커 버튼은 남은 효과음까지 끄고, 다시 누르면 효과음만 돌아옵니다.
      await tester.tap(find.bySemanticsLabel('소리 끄기'));
      await tester.pump();
      expect((store.music, store.effects), (false, false));
      await tester.tap(find.bySemanticsLabel('소리 켜기'));
      await tester.pump();
      expect((store.music, store.effects), (false, true));
    });
  });
}
