import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<RiverGame> makeGame([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues(saved);
  final game = RiverGame(await Store.open(), Sfx());
  game.onGameResize(Vector2(390, 660));
  return game;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('웹 버전에서 저장한 최고 기록과 난이도를 그대로 읽는다', () async {
    final game = await makeGame({'river-lantern-best': 120, 'river-lantern-best-hard': 40, 'river-lantern-best-diff': 'hard'});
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
    for (var i = 0; i < 120; i++) {
      game.update(1 / 60);
    }
    expect(game.score.value, greaterThan(0));
    expect(game.speed, greaterThan(diffs['normal']!.s0));
  });

  test('세 번 부딪히면 게임이 끝나고 최고 기록이 저장된다', () async {
    final game = await makeGame();
    game.start();
    for (var hit = 0; hit < maxLives; hit++) {
      game.inv = 0;
      game.obs = [Obstacle.rock(game.boatX, game.boatY - 2, 20, const [(0, 1)])];
      game.update(1 / 60);
    }
    expect(game.lives.value, 0);
    expect(game.phase.value, Phase.crash);
    for (var i = 0; i < 70; i++) {
      game.update(1 / 60);
    }
    expect(game.phase.value, Phase.over);
    expect(game.best.value, game.score.value);
  });
}
