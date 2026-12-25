import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/art.dart';
import 'package:river_lantern/dock.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/letters.dart';
import 'package:river_lantern/main.dart';
import 'package:river_lantern/progress.dart';
import 'package:river_lantern/store.dart';
import 'package:river_lantern/tutorial.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show FakeSfx;

/// 대표 화면 크기(논리 px, 근사값).
const screens = {
  '갤럭시 Z 폴드 겉화면': Size(344, 882),
  '갤럭시 S24': Size(360, 780),
  'iPhone SE': Size(375, 667),
  'iPhone 14 Pro': Size(393, 852),
  '갤럭시 A 시리즈': Size(412, 915),
  '갤럭시 Z 폴드 펼침': Size(673, 841),
  '갤럭시 탭': Size(800, 1280),
};

/// 앱에서 직접 그리는 그림들의 이름.
final _painters = RegExp(r'class (_\w+) extends CustomPainter')
    .allMatches(File('lib/main.dart').readAsStringSync())
    .map((m) => m[1])
    .toSet();

/// 화면에 있는 작은 그림 가운데 제 칸을 벗어나 옆의 글자를 가리는 것. 은은한 빛은 넘쳐도 됩니다.
Future<Set<String>> spilled(WidgetTester tester) async {
  const m = 60;
  final out = <String>{};
  for (final e in find.byType(CustomPaint).evaluate()) {
    final painter = (e.widget as CustomPaint).painter;
    final size = e.size;
    if (painter == null || size == null || !_painters.contains('${painter.runtimeType}')) continue;
    final w = size.width.ceil() + 2 * m, h = size.height.ceil() + 2 * m;
    final rec = ui.PictureRecorder();
    painter.paint(ui.Canvas(rec)..translate(m * 1.0, m * 1.0), size);
    final d = await tester.runAsync(() async => (await (await rec.endRecording().toImage(w, h)).toByteData())!);
    var over = 0;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final inside = x >= m - 3 && x < m + size.width + 3 && y >= m - 3 && y < m + size.height + 3;
        if (!inside && d!.getUint8((y * w + x) * 4 + 3) > 110) over++;
      }
    }
    if (over > 0) out.add('${painter.runtimeType} $size: $over px');
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final MapEntry(key: name, value: size) in screens.entries) {
    for (final (scale, withArt) in [(1.0, false), (2.0, false), (1.0, true), (2.0, true)]) {
      testWidgets(
          '$name ${size.width.toInt()}x${size.height.toInt()}, 글자 크기 ×$scale${withArt ? ', 테마 그림' : ''}: 모든 화면이 넘치지 않는다',
          (tester) async {
        final art = withArt ? await tester.runAsync(Art.load) : null;
        // 메뉴의 지금 배와 게임 오버의 새 배 그림을 미리 읽어 둡니다(테스트의 가짜 시계에서는 그림 풀기가 끝나지 않음).
        if (art != null) await tester.runAsync(() => Future.wait([art.boats(0), art.boats(2)]));
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        SharedPreferences.setMockInitialValues({'river-lantern-best': 98765});
        final store = await Store.open();
        await tester.pumpWidget(RiverApp(store: store, art: art, sfx: FakeSfx(muted: true)));
        await tester.pump(const Duration(milliseconds: 100));
        final game = tester.widget<GameWidget<RiverGame>>(find.byType(GameWidget<RiverGame>)).game!;

        Future<void> check(String screen) async {
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull, reason: '$name 의 $screen 화면에서 레이아웃 오류');
          // 그림은 화면 크기와 상관없이 같으므로 한 가지 크기에서만 봅니다.
          if (name == '갤럭시 S24' && scale == 1 && withArt) {
            expect(await spilled(tester), isEmpty, reason: '$screen 화면에서 그림이 칸을 벗어남');
          }
        }

        Future<void> tap(String text) async {
          final f = find.text(text);
          await tester.ensureVisible(f);
          await tester.pump();
          await tester.tap(f);
          await tester.pump(const Duration(milliseconds: 100));
        }

        await check('메뉴');
        await tap('설정');
        await tester.pump(const Duration(milliseconds: 300));
        await check('설정');
        expect(find.text('배경음'), findsOneWidget);
        await tap('닫기');
        await tester.pump(const Duration(milliseconds: 300));
        await check('설정을 닫은 뒤');
        expect(find.text('배경음'), findsNothing);
        await tap('조작 배우기');
        for (final s in LessonStep.values) {
          game.lesson!.view.value = (step: s, n: 1);
          await check('튜토리얼(${s.title})');
          await tester.pump(const Duration(milliseconds: 300));
          // 안내 글이 건너뛰기 버튼이나 배를 가리지 않습니다.
          final note = tester.getRect(find.ancestor(of: find.text(s.title), matching: find.byType(Container)).first);
          final river = tester.getRect(find.byType(GameWidget<RiverGame>));
          expect(note.overlaps(tester.getRect(find.text('건너뛰기'))), isFalse, reason: '$name ${s.title}');
          expect(note.bottom, lessThan(river.top + game.boatY - 150), reason: '$name ${s.title}');
        }
        game.phase.value = Phase.over;
        await check('튜토리얼을 마친 화면');
        await tap('메뉴로');
        await tap('편지 한 통이 와 있어요');
        expect(find.text(firstLetter.title), findsOneWidget);
        await check('첫 편지');
        await tap('접어 두기');
        game.start();
        await check('플레이');
        game.stars.value = 3; // 별 진행 표시
        await check('플레이(별 3/5)');
        game.pause();
        await check('일시정지');
        game.resume();
        game.score.value = 99999;
        game.got = 999;
        game.lanterns = 123456;
        game.maxChain = 999;
        game.grazes = 999;
        game.cause = 'pillar';
        // 레벨이 여러 단계 오르고 새 배를 얻는 가장 긴 게임 오버 화면
        game.reward = RunReward(xpBefore: 0, gain: xpForLevel(12));
        game.phase.value = Phase.over;
        await check('게임 오버');
        await tester.pump(const Duration(seconds: 2));
        await check('게임 오버(레벨 업 표시 후)');

        // 이번 판에 편지를 완성한 게임 오버 → 다시 하기를 누르면 답장이 먼저 펼쳐짐 → 장식을 달고 출발
        game.stars.value = firstLetter.goal;
        game.store.letterStars = firstLetter.goal;
        game.phase.value = Phase.play;
        game.phase.value = Phase.over;
        await check('게임 오버(창문에 별)');
        expect(find.text('창가에 별이 켜졌어요'), findsOneWidget);
        await tap('다시 하기');
        expect(find.text('답장이 왔어요'), findsOneWidget);
        await check('답장');
        await tap('돛에 별을 달고 출발');
        expect(game.phase.value, Phase.play);
        expect(game.deco.value, decoStar);
        await check('플레이(별 편지호)');
        game.pause();
        game.toMenu();
        await check('메뉴(장식 고르기)');
        expect(find.text(firstLetter.reward), findsOneWidget);

        // 첫 답장을 읽으면 두 번째 편지가 옵니다 → 연꽃 못의 방울 등불 → 답장 → 뱃머리 방울
        await tap('편지 한 통이 와 있어요');
        expect(find.text(secondLetter.title), findsOneWidget);
        await check('두 번째 편지');
        await tap('접어 두기');
        expect(find.text(practiceLabel(1)), findsNothing);
        game.store.reached = 1;
        await tap('편지 한 통이 와 있어요');
        await check('두 번째 편지(연습 가능)');
        await tap(practiceLabel(1));
        expect(game.practice, 1);
        expect(find.text('편지 연습 · 기록 제외'), findsOneWidget);
        await check('편지 연습');
        game.phase.value = Phase.over;
        await check('연습 결과');
        await tap('한 번 더 연습');
        expect(game.phase.value, Phase.play);
        game.phase.value = Phase.over;
        await tester.pump();
        await tap('메뉴로');
        game.start();
        expect(game.runLetter, 1);
        game.phase.value = Phase.over;
        await check('게임 오버(연습 버튼)');
        expect(find.text(practiceLabel(1)), findsOneWidget);
        game.start();
        game.bells.value = 2;
        await check('플레이(방울 2/3)');
        game.bells.value = secondLetter.goal;
        game.store.setLetterProgress(1, secondLetter.goal);
        game.phase.value = Phase.over;
        await check('게임 오버(풍경 소리)');
        expect(find.text(secondLetter.doneText), findsOneWidget);
        await tap('다시 하기');
        expect(find.text('답장이 왔어요'), findsOneWidget);
        await check('두 번째 답장');
        await tap(secondLetter.go);
        expect(game.deco.value, decoBell);
        game.pause();
        game.toMenu();
        await check('메뉴(장식 셋)');
        await tap(firstLetter.reward);
        expect(game.deco.value, decoStar);
        await tap('없음');
        expect(game.deco.value, '');

        // 세 번째 편지 → 돌다리에 등 걸기 → 답장 → 엽서 → 반대쪽 그림 → 달토끼배
        await tap('편지 한 통이 와 있어요');
        expect(find.text(thirdLetter.title), findsOneWidget);
        await check('세 번째 편지');
        await tap('접어 두기');
        game.start();
        expect(game.runLetter, 2);
        await check('플레이(등 0/1)');
        game.bridge.value = 1;
        game.lamps.value = lampMoon;
        game.lamp.value = lampMoon;
        game.store.setLetterProgress(2, 1);
        game.phase.value = Phase.over;
        await check('게임 오버(등이 걸림)');
        expect(find.text(thirdLetter.doneText), findsOneWidget);
        await tap('다시 하기');
        await check('세 번째 답장');
        await tap(thirdLetter.go);
        expect(find.text('강가에서 온 엽서'), findsOneWidget);
        await check('엽서');
        await tap('접어 두기');
        game.toMenu();
        await check('메뉴(반대쪽 그림이 남음)');
        game.store.reached = 2;
        await tap(thirdLetter.title);
        expect(find.text('답장'), findsOneWidget); // 다 읽은 편지는 답장까지 함께 보입니다
        await check('읽은 편지 다시 보기(다리 등 고르기)');
        await tap('눌러서 펼쳐 보기');
        expect(find.text('강가에서 온 엽서'), findsOneWidget);
        await tap('출발하기');
        expect(game.runLamps, isTrue);
        await check('플레이(그림 1/2)');
        game.lamps.value = RiverGame.allLamps;
        game.setDeco(decoRabbit);
        game.phase.value = Phase.over;
        await check('게임 오버(달토끼배)');
        expect(find.text('달과 토끼를 모두 모았어요'), findsOneWidget);
        game.toMenu();
        await check('메뉴(장식 넷)');
        expect(find.text('달토끼배'), findsOneWidget);
        await tap(thirdLetter.title);
        await tester.ensureVisible(find.bySemanticsLabel('다리에 토끼 등 걸기'));
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('다리에 토끼 등 걸기'));
        await tester.pump();
        expect(game.lamp.value, lampRabbit);
        await tap('접어 두기');

        // 나루의 등불길과 첫 후일담(앞에서 많이 넣어 둔 등불 수를 되돌리고 시작)
        game.lanterns = 0;
        game.store.dock = 0;
        game.start();
        game.lanterns = dockLightsAt;
        game.store.news = newsArrived;
        game.phase.value = Phase.over;
        await check('게임 오버(등불길과 안부 편지)');
        expect(find.text('나루에 등불길이 생겼어요'), findsOneWidget);
        await tap('다시 하기');
        expect(find.text(nightBoatStory.title), findsOneWidget);
        await check('안부 편지');
        await tap(nightBoatStory.go);
        expect((game.dockOpening, game.nightBoat), (true, true));
        await check('플레이(등불길)');
        game.pause();
        game.toMenu();
        await check('메뉴(안부 편지를 읽은 뒤)');
        await tap(thirdLetter.title);
        await check('읽은 편지(안부 편지 다시 읽기)');
        await tap('안부 편지 다시 읽기');
        await check('안부 편지 다시 보기');
        await tap('접어 두기');

        // 강폭은 넓은 화면에서도 최대값을 넘지 않는다
        expect(game.W - 2 * game.bank, lessThanOrEqualTo(maxRiver + .001));
      });
    }
  }
}
