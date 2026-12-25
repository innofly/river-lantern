// 소용돌이 그림: 도는 물살과 휘말려 드는 꽃잎.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:river_lantern/store.dart';
import 'package:river_lantern/sound.dart';
import 'package:flame/game.dart';
import 'package:river_lantern/art.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/theme.dart';
import 'package:river_lantern/whirl.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // 납작하게 그리기 전의, 가운데에서 떨어진 거리
  double far(int i, double t) {
    final p = whirlPetal(i, t);
    return math.sqrt(p.x * p.x + p.y * p.y);
  }

  test('테마마다 물살과 꽃잎 그림이 있다', () {
    for (final t in themes) {
      for (final n in ['whirl', 'whirl_petal']) {
        expect(allArtPaths(), contains('$artRoot/${t.folder}/$n.webp'));
      }
    }
    expect(allArtPaths(), contains('$artRoot/common/fx/whirl_hole.webp'));
  });

  test('꽃잎은 끌어당기는 범위 안에서 한 방향으로 돌며 가운데로 빨려 들고, 눈앞에서 갑자기 튀지 않는다', () {
    for (var i = 0; i < whirlPetals; i++) {
      var laps = 0;
      for (var t = 0.0; t < 20; t += 1 / 60) {
        final a = whirlPetal(i, t), b = whirlPetal(i, t + 1 / 60);
        expect(far(i, t), lessThanOrEqualTo(whirlPull));
        if (far(i, t + 1 / 60) > far(i, t)) {
          // 다시 바깥에서 시작하는 순간에는 앞뒤 모두 보이지 않습니다.
          laps++;
          expect(a.alpha, lessThan(.05));
          expect(b.alpha, lessThan(.05));
          continue;
        }
        final turn = math.atan2(a.x * b.y - a.y * b.x, a.x * b.x + a.y * b.y);
        expect(turn, inExclusiveRange(0, .2), reason: '시계 방향으로만');
        expect((a.alpha - b.alpha).abs(), lessThan(.12));
      }
      expect(laps, inInclusiveRange(2, 8));
    }
    // 늘 몇 장은 보입니다.
    for (var t = 0.0; t < 20; t += .1) {
      expect([for (var i = 0; i < whirlPetals; i++) whirlPetal(i, t).alpha].where((a) => a > .6).length, greaterThan(2));
    }
  });

  testWidgets('물 위에 납작하고 어두운 구멍으로 그려지고, 시간이 지나면 돈다', (tester) async {
    await tester.runAsync(() async {
      final art = await Art.load();
      Future<List<int>> shot(int look, double t, bool whirl) async {
        final rec = ui.PictureRecorder();
        final c = ui.Canvas(rec)..drawColor(themes[look].id == ThemeId.festival ? const ui.Color(0xFF120E32) : const ui.Color(0xFF032626), ui.BlendMode.src);
        final th = themes[look];
        if (whirl) drawWhirlArt(c, art.of(th, 'whirl'), art.common('fx/whirl_hole'), art.of(th, 'whirl_petal'), 195, 300, t);
        final im = await rec.endRecording().toImage(390, 700);
        final d = await im.toByteData();
        return d!.buffer.asUint8List();
      }

      int light(List<int> px, int x, int y) => px[(y * 390 + x) * 4] + px[(y * 390 + x) * 4 + 1] + px[(y * 390 + x) * 4 + 2];
      for (var look = 0; look < themes.length; look++) {
        final a = await shot(look, 1, true), none = await shot(look, 1, false), b = await shot(look, 1.6, true);
        final none2 = await shot(look, 1.6, false);
        expect(light(a, 195, 300), lessThan(60), reason: '가운데는 어두움');
        var wide = 0, tall = 0, moved = 0;
        for (var i = -90; i <= 90; i++) {
          if ((light(a, 195 + i, 300) - light(none, 195 + i, 300)).abs() > 12) wide = math.max(wide, i.abs());
          if ((light(a, 195, 300 + i) - light(none, 195, 300 + i)).abs() > 12) tall = math.max(tall, i.abs());
          final da = light(a, 195 + i, 320) - light(none, 195 + i, 320), db = light(b, 195 + i, 320) - light(none2, 195 + i, 320);
          if ((da - db).abs() > 12) moved++;
        }
        expect(wide, inInclusiveRange(50, 82), reason: 'look $look');
        expect(tall / wide, inInclusiveRange(.45, .8), reason: 'look $look 위에서 비스듬히 본 모양');
        expect(moved, greaterThan(15), reason: 'look $look');
      }
    });
  });

  testWidgets("'동작 줄이기'를 켜면 돌지 않는다", (t) async {
    final art = (await t.runAsync(Art.load))!;
    SharedPreferences.setMockInitialValues({'river-lantern-tutorial': true});
    final g = RiverGame(await Store.open(), Sfx(muted: true), art: art, seed: 1)..onGameResize(Vector2(390, 700));
    g.start();
    g.obs = [Obstacle.whirl(195, 300)];
    g.flies = [];
    g.streaks = [];
    Future<int> moved() async {
      final shots = <ByteData>[];
      for (final time in [2.0, 3.2]) {
        g.t = time;
        final rec = ui.PictureRecorder();
        g.render(ui.Canvas(rec));
        shots.add((await t.runAsync(() async => (await (await rec.endRecording().toImage(390, 700)).toByteData())!))!);
      }
      var n = 0;
      for (var y = 260; y < 340; y++) {
        for (var x = 125; x < 265; x++) {
          final i = (y * 390 + x) * 4;
          if ((shots[0].getUint8(i + 1) - shots[1].getUint8(i + 1)).abs() > 12) n++;
        }
      }
      return n;
    }

    expect(await moved(), greaterThan(500));
    g.reduceMotion = true;
    expect(await moved(), 0);
  });
}
