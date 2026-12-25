import 'dart:io';

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/progress.dart';
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<RiverGame> gameWith({Map<String, Object> saved = const {}}) async {
  SharedPreferences.setMockInitialValues(saved);
  final game = RiverGame(await Store.open(), Sfx(muted: true));
  game.onGameResize(Vector2(390, 660));
  return game;
}

/// 점수 [dist]m에서 배 세 척을 모두 잃어 판을 끝냅니다.
void crashOut(RiverGame game, double dist) {
  game.start();
  game.untilNext = 1e9;
  game.dist = dist;
  for (var hit = 0; hit < maxLives; hit++) {
    game.inv = 0;
    game.obs = [Obstacle.rock(game.boatX, game.boatY - 2, 20, const [(0, 1)])];
    game.update(1 / 60);
  }
  for (var i = 0; i < 70; i++) {
    game.update(1 / 60);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('레벨 계산', () {
    test('경험치 0은 레벨 1, 200부터 레벨 2, 최고 레벨은 100', () {
      expect(xpForLevel(1), 0);
      expect(xpForLevel(2), 200);
      // README의 배 단계 표
      final readme = File('README.md').readAsStringSync();
      for (final b in boatTiers) {
        final n = '${xpForLevel(b.level)}'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
        expect(readme, contains('| ${b.level} | ${b.name} | $n |'));
      }
      expect(levelForXp(0), 1);
      expect(levelForXp(199), 1);
      expect(levelForXp(200), 2);
      expect(levelForXp(1 << 30), maxLevel);
      expect(levelProgress(1 << 30), 1);
    });

    test('모든 레벨의 경계가 맞고, 오르는 데 드는 경험치는 점점 늘어난다', () {
      for (var l = 2; l <= maxLevel; l++) {
        expect(levelForXp(xpForLevel(l)), l);
        expect(levelForXp(xpForLevel(l) - 1), l - 1);
        expect(xpForLevel(l) - xpForLevel(l - 1), xpToNext(l - 1));
        if (l > 2) expect(xpToNext(l - 1), greaterThan(xpToNext(l - 2)));
      }
    });

    test('배는 지금 레벨 이하에서 가장 높은 단계를 쓴다', () {
      expect(tierForLevel(1), 0);
      expect(tierForLevel(4), 0);
      expect(tierForLevel(5), 1);
      expect(boatTiers[tierForLevel(23)].name, '달빛배'); // 그림 팩 설명의 예: 레벨 23은 lv020
      expect(boatTiers[tierForLevel(100)].file, 'lv100');
      expect(nextTier(23)!.level, 30);
      expect(nextTier(100), isNull);
    });

    test('한 판에 여러 단계를 넘으면 가장 높은 배를 얻는다', () {
      final r = RunReward(xpBefore: xpForLevel(4), gain: xpForLevel(12) - xpForLevel(4));
      expect(r.levelBefore, 4);
      expect(r.levelAfter, 12);
      expect(r.leveledUp, isTrue);
      expect(r.newBoat!.name, '꽃잎배');
      expect(RunReward(xpBefore: xpForLevel(5), gain: 10).newBoat, isNull);
    });
  });

  group('경험치 저장', () {
    test('판이 끝나면 점수만큼 경험치가 쌓이고 폰에 저장된다', () async {
      final game = await gameWith();
      expect(game.level.value, 1);
      crashOut(game, 250);
      expect(game.phase.value, Phase.over);
      final s = game.score.value;
      expect(game.reward!.gain, s);
      expect(game.xp, s);
      expect(game.level.value, levelForXp(s));
      expect(game.level.value, greaterThan(1));

      // 앱을 다시 켜도 이어집니다. 최고 기록 등 다른 저장 값은 그대로입니다.
      final again = RiverGame(game.store, Sfx(muted: true));
      expect(again.xp, s);
      expect(again.level.value, game.level.value);
      expect(again.best.value, s);
    });

    test('레벨 5를 넘는 판이 끝나면 촛불배를 얻고 다음 판부터 그 배를 쓴다', () async {
      final game = await gameWith(saved: {'river-lantern-xp': xpForLevel(5) - 50});
      expect(game.boatTier, 0);
      crashOut(game, 60);
      expect(game.reward!.leveledUp, isTrue);
      expect(game.reward!.newBoat!.name, '촛불배');
      expect(game.boatTier, 1);
      game.start();
      expect(game.reward, isNull);
      expect(game.boatTier, 1);
    });

    test('일시정지 중에 메뉴로 나간 판은 경험치를 주지 않는다', () async {
      final game = await gameWith();
      game.start();
      game.dist = 300;
      game.update(1 / 60);
      game.pause();
      game.toMenu();
      expect(game.xp, 0);
      expect(game.store.xp, 0);
      expect(game.reward, isNull);
    });
  });
}
