import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/art.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/level.dart';
import 'package:river_lantern/progress.dart';
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:river_lantern/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('필요한 그림 파일이 모두 있고 pubspec 에 등록된 폴더 안에 있다', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final p in [...allArtPaths(), ...allBoatPaths()]) {
      expect(File(p).existsSync(), isTrue, reason: '$p 가 없음');
      final folder = p.substring(0, p.lastIndexOf('/') + 1);
      expect(pubspec.contains('- $folder'), isTrue, reason: '$folder 가 pubspec 에 없음');
    }
  });

  test('테마 3개가 구간 3개와 짝지어져 있다', () {
    expect(themes.length, ThemeId.values.length);
    for (var i = 0; i < themes.length; i++) {
      expect(themes[i].id.index, i);
    }
    expect(sections.map((s) => s.theme).toSet(), ThemeId.values.toSet());
  });

  testWidgets('레벨별 배 8단계를 모두 읽고, 각 단계로 세 테마에서 배를 그린다', (tester) async {
    final art = (await tester.runAsync(Art.load))!;
    final base = art.count;
    expect(allBoatPaths().length, boatTiers.length * 3 * 3);
    SharedPreferences.setMockInitialValues({});
    final store = await Store.open();
    for (var tier = 0; tier < boatTiers.length; tier++) {
      await tester.runAsync(() => art.boats(tier));
      for (final t in themes) {
        for (final l in boatLayers) {
          expect(art.boat(t, tier, l), isNotNull, reason: '${t.folder} ${boatTiers[tier].file} $l');
        }
      }
      final game = RiverGame(store, Sfx(muted: true), seed: 3, art: art);
      game.onGameResize(Vector2(390, 760));
      game.xp = xpForLevel(boatTiers[tier].level);
      game.level.value = levelForXp(game.xp);
      expect(game.boatTier, tier);
      game.start();
      game.inv = 1e9;
      for (final m in [0.0, 298.0, 648.0]) {
        game.dist = m;
        for (var i = 0; i < 90; i++) {
          game.update(1 / 60);
          game.inv = 1e9;
          if (i % 30 == 0) {
            final rec = ui.PictureRecorder();
            game.render(ui.Canvas(rec));
            rec.endRecording().dispose();
          }
        }
      }
    }
    expect(art.count, base + allBoatPaths().length);
    // 같은 단계를 다시 읽어도 새로 읽지 않습니다.
    expect(identical(art.boats(2), art.boats(2)), isTrue);
  });

  testWidgets('모든 그림을 읽고, 세 테마를 여러 화면 크기에서 오류 없이 그린다', (tester) async {
    final art = (await tester.runAsync(Art.load))!;
    expect(art.count, allArtPaths().length);
    // 풀어 놓은 그림 전체가 휴대폰에서 부담 없는 크기인지 확인합니다(약 40MB 미만).
    expect(art.bytes, lessThan(40 << 20));

    SharedPreferences.setMockInitialValues({});
    final store = await Store.open();
    for (final size in [
      Vector2(344, 882),
      Vector2(360, 640),
      Vector2(393, 852),
      Vector2(673, 841),
      Vector2(800, 1280),
    ]) {
      final game = RiverGame(store, Sfx(muted: true), seed: 7, art: art);
      game.onGameResize(size);
      game.start();
      game.inv = 1e9; // 부딪혀 끝나지 않게 합니다.
      // 처음부터 세 구간을 차례로 지나며(구간이 바뀌는 섞임 포함) 그립니다.
      for (final m in [0.0, 298.0, 648.0, 1048.0]) {
        game.dist = m;
        for (var i = 0; i < 240; i++) {
          game.update(1 / 60);
          game.inv = 1e9;
          if (i % 20 == 0) {
            final rec = ui.PictureRecorder();
            game.render(ui.Canvas(rec));
            rec.endRecording().dispose();
          }
        }
      }
      expect(game.phase.value, Phase.play);
      expect(game.props, isNotEmpty);
      // 강둑 장식은 화면 아래로 빠지면 위로 다시 올라가 돌고, 오래 달려도 이웃한 장식 사이가 240px보다 벌어지지 않습니다.
      for (final side in const [-1, 1]) {
        final ys = [for (final p in game.props) if (p.side == side) p.y]..sort();
        expect(ys.first, lessThan(0));
        expect(ys.last, lessThanOrEqualTo(size.y + 150 + 10));
        for (var i = 1; i < ys.length; i++) {
          expect(ys[i] - ys[i - 1], lessThanOrEqualTo(240 + .001));
        }
      }
    }
  });
}
