import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/level.dart';
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<RiverGame> makeGame({Map<String, Object> saved = const {}, double width = 390}) async {
  SharedPreferences.setMockInitialValues(saved);
  final game = RiverGame(await Store.open(), Sfx());
  game.onGameResize(Vector2(width, 660));
  return game;
}

/// 시작한 뒤 패턴이 저절로 나오지 않게 멈춰 둡니다.
Future<RiverGame> quietGame({double width = 390}) async {
  final game = await makeGame(width: width);
  game.start();
  game.untilNext = 1e9;
  return game;
}

void frames(RiverGame game, int n) {
  for (var i = 0; i < n; i++) {
    game.update(1 / 60);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('저장과 진행', () {
    test('웹 버전에서 저장한 최고 기록과 난이도를 그대로 읽는다', () async {
      final game = await makeGame(
          saved: {'river-lantern-best': 120, 'river-lantern-best-hard': 40, 'river-lantern-best-diff': 'hard'});
      expect(game.diff.id, 'hard');
      expect(game.best.value, 40);
      game.setDiff('normal');
      expect(game.best.value, 120);
    });

    test('시작하면 배 3척으로 플레이 상태가 되고, 시간이 지나면 점수가 오른다', () async {
      final game = await makeGame();
      game.start();
      expect(game.phase.value, Phase.play);
      expect(game.lives.value, maxLives);
      game.inv = 999; // 충돌 무시
      frames(game, 120);
      expect(game.score.value, greaterThan(0));
      expect(game.speed, greaterThan(diffs['normal']!.s0));
    });

    test('세 번 부딪히면 게임이 끝나고 최고 기록이 저장된다', () async {
      final game = await quietGame();
      for (var hit = 0; hit < maxLives; hit++) {
        game.inv = 0;
        game.obs = [Obstacle.rock(game.boatX, game.boatY - 2, 20, const [(0, 1)])];
        game.update(1 / 60);
      }
      expect(game.lives.value, 0);
      expect(game.phase.value, Phase.crash);
      frames(game, 70);
      expect(game.phase.value, Phase.over);
      expect(game.best.value, game.score.value);
    });
  });

  group('연속 수집', () {
    test('배율은 5개마다 오르고 ×5에서 멈춘다', () {
      expect([0, 4, 5, 9, 10, 15, 20, 99].map(multiplierFor), [1, 1, 2, 2, 3, 4, 5, 5]);
    });

    test('등불을 연달아 모으면 배율만큼 점수를 받고, 시간이 지나면 끊긴다', () async {
      final game = await quietGame();
      for (var i = 0; i < 6; i++) {
        game.lans = [Lantern(game.boatX, game.boatY - 2, 0)];
        game.update(1 / 60);
      }
      expect(game.chain, 6);
      expect(game.maxChain, 6);
      expect(game.mult, 2);
      // 1~4번째는 10점씩, 5번째부터 ×2라 20점씩
      expect(game.bonus, 4 * 10 + 2 * 20);

      frames(game, (chainWindow * 60).ceil() + 5);
      expect(game.chain, 0);
      expect(game.mult, 1);
    });

    test('부딪히면 연속이 끊긴다', () async {
      final game = await quietGame();
      game.lans = [Lantern(game.boatX, game.boatY - 2, 0)];
      game.update(1 / 60);
      expect(game.chain, 1);
      game.obs = [Obstacle.rock(game.boatX, game.boatY - 2, 20, const [(0, 1)])];
      game.update(1 / 60);
      expect(game.chain, 0);
    });
  });

  group('아슬아슬', () {
    Future<RiverGame> passRock(double gap) async {
      final game = await quietGame();
      game.inv = 0;
      const r = 20.0;
      final x = game.boatX + r * .86 + boatRadius + gap;
      game.obs = [Obstacle.rock(x, game.boatY - 200, r, const [(0, 1)])];
      frames(game, 120);
      return game;
    }

    test('바위 옆을 좁게 지나가면 보너스를 받는다', () async {
      final game = await passRock(8);
      expect(game.lives.value, maxLives);
      expect(game.grazes, 1);
      expect(game.bonus, 5);
    });

    test('넉넉하게 지나가면 보너스가 없다', () async {
      final game = await passRock(40);
      expect(game.grazes, 0);
    });
  });

  group('구간', () {
    test('거리에 따라 갈대밭 → 대나무 숲 → 마을 축제 → 다시 갈대밭', () {
      expect(sectionIndexAt(0), 0);
      expect(sectionIndexAt(299), 0);
      expect(sectionIndexAt(300), 1);
      expect(sectionIndexAt(649), 1);
      expect(sectionIndexAt(650), 2);
      expect(sectionIndexAt(1049), 2);
      expect(sectionIndexAt(1050), 3);
      expect(sections[sectionIndexAt(1050) % sections.length].name, '갈대밭');
    });

    test('구간이 바뀌면 이름이 뜨고 새 장애물 패턴이 열린다', () async {
      final game = await quietGame();
      expect(game.tier, 0);
      game.dist = 301;
      game.update(1 / 60);
      expect(game.section.name, '대나무 숲');
      expect(game.tier, 1);
      expect(game.bannerT, greaterThan(0));
      game.dist = 651;
      game.update(1 / 60);
      expect(game.section.name, '마을 축제');
      expect(game.tier, 2);
    });

    test('소용돌이는 배를 가운데로 끌어당긴다', () async {
      final game = await quietGame();
      final startX = game.boatX;
      game.inv = 999;
      game.obs = [Obstacle.whirl(startX + 50, game.boatY)];
      game.obs.first.y = game.boatY; // 배 옆에 고정
      game.update(1 / 60);
      expect(game.boatX, greaterThan(startX));
    });
  });

  group('패턴', () {
    test('모든 패턴은 어느 높이에서든 배가 빠져나갈 틈이 있다', () async {
      for (final width in [360.0, 390.0, 430.0]) {
        for (final p in patterns) {
          for (final mirror in [false, true]) {
            final game = await quietGame(width: width);
            game.obs = [];
            game.lans = [];
            game.spawnPattern(p, mirror: mirror);
            final solid = game.obs;
            if (solid.isEmpty) continue;
            final top = solid.map((o) => o.y - 60).reduce((a, b) => a < b ? a : b);
            final bottom = solid.map((o) => o.y + 80).reduce((a, b) => a > b ? a : b);
            for (var y = top; y <= bottom; y += 2) {
              var open = false;
              for (var x = game.bank + 22; x <= game.W - game.bank - 22; x += 2) {
                if (solid.every((o) => game.gapTo(o, x, y) >= 4)) {
                  open = true;
                  break;
                }
              }
              expect(open, isTrue, reason: '"${p.name}" 패턴이 화면 폭 $width, 반전 $mirror 일 때 y=$y 에서 막혀 있음');
            }
          }
        }
      }
    });

    test('패턴은 구간 단계에 맞게만 나온다', () async {
      final game = await quietGame();
      for (var i = 0; i < 200; i++) {
        game.obs = [];
        game.lans = [];
        game.untilNext = 0;
        game.update(1 / 60);
        final name = game.lastPattern;
        expect(patterns.firstWhere((p) => p.name == name).tier, 0);
      }
    });
  });
}
