import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/art.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/main.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final MapEntry(key: name, value: size) in screens.entries) {
    for (final (scale, withArt) in [(1.0, false), (2.0, false), (1.0, true), (2.0, true)]) {
      testWidgets(
          '$name ${size.width.toInt()}x${size.height.toInt()}, 글자 크기 ×$scale${withArt ? ', 테마 그림' : ''}: 모든 화면이 넘치지 않는다',
          (tester) async {
        final art = withArt ? await tester.runAsync(Art.load) : null;
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        SharedPreferences.setMockInitialValues({'river-lantern-best': 98765});
        final store = await Store.open();
        await tester.pumpWidget(RiverApp(store: store, art: art));
        await tester.pump(const Duration(milliseconds: 100));
        final game = tester.widget<GameWidget<RiverGame>>(find.byType(GameWidget<RiverGame>)).game!;

        Future<void> check(String screen) async {
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull, reason: '$name 의 $screen 화면에서 레이아웃 오류');
        }

        await check('메뉴');
        game.start();
        await check('플레이');
        game.pause();
        await check('일시정지');
        game.resume();
        game.score.value = 99999;
        game.got = 999;
        game.maxChain = 999;
        game.grazes = 999;
        game.cause = 'whirl';
        game.phase.value = Phase.over;
        await check('게임 오버');

        // 강폭은 넓은 화면에서도 최대값을 넘지 않는다
        expect(game.W - 2 * game.bank, lessThanOrEqualTo(maxRiver + .001));
      });
    }
  }
}
