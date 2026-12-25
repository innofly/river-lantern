import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/level.dart';
import 'package:river_lantern/paint.dart' show decorRowShift;
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<RiverGame> makeGame(
    {Map<String, Object> saved = const {}, double width = 390, double height = 660, int? seed, Sfx? sfx}) async {
  SharedPreferences.setMockInitialValues(saved);
  final game = RiverGame(await Store.open(), sfx ?? Sfx(), seed: seed);
  game.onGameResize(Vector2(width, height));
  return game;
}

/// 시작한 뒤 패턴이 저절로 나오지 않게 멈춰 둡니다.
Future<RiverGame> quietGame({double width = 390}) async {
  final game = await makeGame(width: width);
  game.start();
  game.untilNext = 1e9;
  return game;
}

void frames(RiverGame game, int n, {int fps = 60}) {
  for (var i = 0; i < n; i++) {
    game.update(1 / fps);
  }
}

/// 소리 장치 없이 배경음 상태만 기록하는 가짜 재생기.
class FakeAmbient implements Ambient {
  bool paused = false;
  double volume = -1;
  @override
  Future<void> pause() async => paused = true;
  @override
  Future<void> resume() async => paused = false;
  @override
  Future<void> setVolume(double v) async => volume = v;
  int rewinds = 0;
  @override
  Future<void> rewind() async => rewinds++;
  bool disposed = false;
  @override
  Future<void> dispose() async => disposed = true;
}

class FakeSfx extends Sfx {
  FakeSfx({super.muted, super.music, super.effects});

  final ambient = FakeAmbient();
  Completer<void>? gate;
  int failures = 0;
  int loads = 0;

  @override
  Future<void> preload() async {
    loads++;
    if (failures > 0) {
      failures--;
      throw Exception('소리 파일을 읽지 못함');
    }
    await gate?.future;
  }

  @override
  Future<Ambient> openAmbient(double volume) async => ambient..volume = volume;

  final opened = <String, FakeAmbient>{};
  int songFailures = 0;

  @override
  Future<Ambient> openSong(String file) async {
    if (songFailures > 0) {
      songFailures--;
      throw Exception('음악을 읽지 못함');
    }
    return opened[file] = FakeAmbient()..paused = true;
  }

  @override
  void play(String file, {double volume = 1}) {}
}

/// 강 끝([side] -1 왼쪽, 1 오른쪽)에 배가 붙어 있을 때 패턴 장애물과의 가장 좁은 가로 틈.
/// 움직이는 통나무는 위치가 계속 바뀌므로 뺍니다.
double edgeGap(RiverGame game, int side) {
  final bx = side < 0 ? game.bank + RiverGame.edgeReach : game.W - game.bank - RiverGame.edgeReach;
  var m = double.infinity;
  for (final o in game.obs) {
    if (o.vx != 0) continue;
    final g = game.gapTo(o, bx, o.isRect ? o.y + o.h / 2 : o.y);
    if (g < m) m = g;
  }
  return m;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('저장과 진행', () {
    // 키 이름은 웹 버전과 같지만, 앱과 웹 브라우저 사이에 기록이 공유되지는 않습니다(store.dart 참고).
    test('저장된 난이도별 최고 기록과 마지막 난이도를 읽는다', () async {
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

    test('세 번 부딪히면 게임이 끝나고, 최고 기록은 폰에 저장되며 낮은 점수로 덮이지 않는다', () async {
      Future<void> crashThreeTimes(RiverGame game) async {
        for (var hit = 0; hit < maxLives; hit++) {
          game.inv = 0;
          game.obs = [Obstacle.rock(game.boatX, game.boatY - 2, 20, const [(0, 1)])];
          game.update(1 / 60);
        }
        frames(game, 70);
      }

      final game = await quietGame();
      game.dist = 52;
      await crashThreeTimes(game);
      expect(game.lives.value, 0);
      expect(game.phase.value, Phase.over);
      expect(game.score.value, greaterThanOrEqualTo(52));
      expect(game.newBest, isTrue);
      final saved = game.score.value;
      // 앱을 다시 켠 것처럼 저장소를 새로 열어 읽습니다.
      expect((await Store.open()).best('normal'), saved);

      final next = RiverGame(await Store.open(), Sfx());
      next.onGameResize(Vector2(390, 660));
      expect(next.best.value, saved);
      next.start();
      next.untilNext = 1e9;
      next.dist = 10;
      await crashThreeTimes(next);
      expect(next.newBest, isFalse);
      expect((await Store.open()).best('normal'), saved);
    });

    test('마지막 배를 잃는 순간에는 등불을 모으지 않는다', () async {
      final game = await quietGame();
      game.lives.value = 1;
      game.inv = 0;
      game.obs = [Obstacle.rock(game.boatX, game.boatY - 2, 18, const [(0, 1)])];
      game.lans = [Lantern(game.boatX, game.boatY - 2, 0)];
      game.update(1 / 60);
      expect(game.phase.value, Phase.crash);
      expect(game.got, 0);
      expect(game.bonus, 0);
      expect(game.chain, 0);
    });

    test('일시정지 중에 메뉴로 나가면 그 판은 기록하지 않고 강을 비운다', () async {
      final game = await quietGame();
      game.dist = 80;
      game.obs = [Obstacle.rock(game.boatX, 100, 18, const [(0, 1)])];
      game.lans = [Lantern(game.boatX, 50, 0)];
      game.update(1 / 60);
      game.pause();
      game.toMenu();
      expect(game.phase.value, Phase.menu);
      expect(game.obs, isEmpty);
      expect(game.lans, isEmpty);
      expect(game.score.value, 0);
      expect(game.best.value, 0);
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
    test('거리에 따라 달빛 갈대밭 → 연꽃 못 → 가을 축제 → 다시 달빛 갈대밭', () {
      expect(sectionIndexAt(0), 0);
      expect(sectionIndexAt(299), 0);
      expect(sectionIndexAt(300), 1);
      expect(sectionIndexAt(649), 1);
      expect(sectionIndexAt(650), 2);
      expect(sectionIndexAt(1049), 2);
      expect(sectionIndexAt(1050), 3);
      expect(sections[sectionIndexAt(1050) % sections.length].name, '달빛 갈대밭');
    });

    test('구간이 바뀌면 이름이 뜨고 새 장애물 패턴이 열린다', () async {
      final game = await quietGame();
      expect(game.tier, 0);
      game.dist = 301;
      game.update(1 / 60);
      expect(game.section.name, '연꽃 못');
      expect(game.tier, 1);
      expect(game.bannerT, greaterThan(0));
      game.dist = 651;
      game.update(1 / 60);
      expect(game.section.name, '가을 축제');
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

  group('판정 일관성', () {
    test('화면 갱신 빈도(20·30·60·120Hz)가 달라도 같은 입력이면 결과가 같다', () async {
      // 부딪히며 가는 판과, 부딪히지 않고 세 구간을 모두 지나는 판
      for (final (safe, secs) in [(false, 60), (true, 180)]) {
      final results = <int, String>{};
      for (final fps in [20, 30, 60, 120]) {
        final game = await makeGame(seed: 7);
        game.start();
        if (safe) game.inv = 1e9;
        // 1초마다 배를 다른 곳으로 보냅니다. 화면 끝까지 한 번에 크게 옮기는 입력도 섞었습니다.
        const targets = [.05, .95, .5, .3, .8, .1, .6, .9, .2, .7];
        for (var i = 0; i < secs * fps; i++) {
          if (i % fps == 0) game.aim(game.W * targets[(i ~/ fps) % targets.length]);
          game.update(1 / fps);
        }
        results[fps] = 'phase=${game.phase.value} lives=${game.lives.value} score=${game.score.value} '
            'got=${game.got} maxChain=${game.maxChain} grazes=${game.grazes} dist=${game.dist.toStringAsFixed(6)}';
        if (safe) expect(game.secIdx, greaterThanOrEqualTo(2));
      }
      expect(results.values.toSet(), hasLength(1), reason: results.toString());
      }
    });

    test('초당 20번만 그려도 게임 속 시간은 실제 시간대로 흐른다', () async {
      final game = await quietGame();
      game.inv = 999;
      frames(game, 200, fps: 20);
      expect(game.t, closeTo(10, 1e-6));
    });

    test('강 끝에서 반대쪽 끝을 눌러 크게 움직여도 중간의 바위를 건너뛰지 않는다', () async {
      for (final fps in [20, 60, 120]) {
        final game = await quietGame(width: 430);
        game.inv = 0;
        game.boatX = game.boatTx = game.bank + RiverGame.edgeReach;
        game.obs = [Obstacle.rock(game.boatX + 40, game.boatY - 2, 18, const [(0, 1)])];
        game.aim(game.W);
        frames(game, fps ~/ 5, fps: fps);
        expect(game.lives.value, maxLives - 1, reason: '$fps Hz');
      }
    });

    test('화면 폭이 달라도 강 끝으로 빠져나갈 수 있는지는 패턴마다 같다', () async {
      final game = await quietGame();
      final widths = [for (var w = 320.0; w <= 600; w += 2) w, 673.0, 800.0, 1024.0];
      for (final p in patterns) {
        for (final mirror in [false, true]) {
          for (final rx in [.15, .85]) {
            for (final side in [-1, 1]) {
              game.onGameResize(Vector2(390, 660));
              game.obs = [];
              game.spawnPattern(p, mirror: mirror, randomX: rx);
              final blocked = edgeGap(game, side) < 0;
              for (final w in widths) {
                game.onGameResize(Vector2(w, 660));
                game.obs = [];
                game.spawnPattern(p, mirror: mirror, randomX: rx);
                final g = edgeGap(game, side);
                final where = '"${p.name}" 반전 $mirror, ${side < 0 ? '왼쪽' : '오른쪽'} 끝, 폭 $w: 틈 $g';
                expect(g < 0, blocked, reason: where);
                // 막힌 곳은 확실히 막히고, 열린 곳은 확실히 열려 있어야 합니다.
                expect(g.abs(), greaterThanOrEqualTo(4), reason: where);
              }
            }
          }
        }
      }
    });

    test('강 끝에 붙어만 있으면 첫 구간을 무사히 지나지 못하고, 결과는 화면 폭과 상관없다', () async {
      for (final seed in [1, 2, 3, 4, 5]) {
        final outcomes = <String>{};
        for (final w in [344.0, 360.0, 375.0, 393.0, 430.0, 800.0]) {
          final game = await makeGame(width: w, seed: seed);
          game.start();
          while (game.phase.value == Phase.play && game.dist < 300) {
            game.aim(0);
            game.update(1 / 60);
          }
          expect(game.lives.value, lessThan(maxLives), reason: 'seed $seed, 폭 $w');
          outcomes.add('${game.lives.value} ${game.dist.toStringAsFixed(3)}');
        }
        expect(outcomes, hasLength(1), reason: 'seed $seed: $outcomes');
      }
    });

    test('등불은 장애물과 같은 속도로 흘러 패턴 모양이 화면 높이와 상관없다', () async {
      final game = await quietGame(width: 800);
      game.onGameResize(Vector2(800, 1154));
      game.inv = 999;
      game.spawnPattern(patterns.firstWhere((p) => p.name == '통나무 뒤 등불'), mirror: false);
      final log = game.obs.first, lantern = game.lans.first;
      final before = log.y - lantern.y;
      frames(game, 120);
      expect(log.y - lantern.y, closeTo(before, 1e-6));
    });
  });

  group('화면 크기 변경', () {
    test('플레이 중 폭이 바뀌면 강 위 물체가 새 강폭 안의 같은 상대 위치로 옮겨지고, 되돌리면 제자리다', () async {
      final game = await quietGame(width: 800);
      game.onGameResize(Vector2(800, 1154));
      game.inv = 999;
      game.spawnPattern(patterns.firstWhere((p) => p.name == '넓은 문'), mirror: false);
      game.spawnPattern(patterns.firstWhere((p) => p.name == '통나무 뒤 등불'), mirror: false);
      double lane(double x) => (x - game.bank - RiverGame.laneMargin) / (game.W - 2 * game.bank - 2 * RiverGame.laneMargin);
      List<double> snap() => [
            for (final o in game.obs) ...[o.isRect ? o.x - game.bank : lane(o.x), game.boatY - o.y],
            for (final l in game.lans) ...[lane(l.base), game.boatY - l.y],
          ];
      final wide = snap();
      final xs = [for (final o in game.obs) o.x, for (final l in game.lans) l.base];

      game.onGameResize(Vector2(360, 780));
      final narrow = snap();
      for (var i = 0; i < wide.length; i++) {
        expect(narrow[i], closeTo(wide[i], 1e-6), reason: '값 $i');
      }
      for (final o in game.obs) {
        final left = o.isRect ? o.x : o.x - o.r * .86, right = o.isRect ? o.x + o.w : o.x + o.r * .86;
        expect(left, greaterThanOrEqualTo(game.bank - 1e-6));
        expect(right, lessThanOrEqualTo(game.W - game.bank + 1e-6));
      }
      for (final l in game.lans) {
        expect(l.base, inInclusiveRange(game.bank, game.W - game.bank));
      }

      game.onGameResize(Vector2(800, 1154));
      final back = [for (final o in game.obs) o.x, for (final l in game.lans) l.base];
      for (var i = 0; i < xs.length; i++) {
        expect(back[i], closeTo(xs[i], 1e-6));
      }
    });

    test('플레이 중 폴드를 여러 번 접고 펼쳐도 물체와 배가 강 안에 있다', () async {
      final game = await makeGame(width: 344, height: 882, seed: 3);
      game.start();
      game.inv = 999;
      for (var round = 0; round < 6; round++) {
        frames(game, 90);
        game.onGameResize(round.isEven ? Vector2(673, 841) : Vector2(344, 882));
        frames(game, 1);
        expect(game.boatX, inInclusiveRange(game.bank, game.W - game.bank));
        for (final o in game.obs) {
          final cx = o.isRect ? o.x + o.w / 2 : o.x;
          expect(cx, inInclusiveRange(game.bank, game.W - game.bank));
        }
      }
    });

    test('넓은 강둑에 더 그리는 장식 줄은 강 바깥쪽으로 옮겨진다', () {
      for (var row = 1; row < 4; row++) {
        expect(decorRowShift(-1, row), lessThan(0)); // 왼쪽 강둑은 더 왼쪽으로
        expect(decorRowShift(1, row), greaterThan(0)); // 오른쪽 강둑은 더 오른쪽으로
      }
    });
  });

  group('소리', () {
    test('일시정지 후 메뉴로 나갔다가 새 판을 시작하면 강물 소리가 다시 난다', () async {
      final sfx = FakeSfx();
      final game = await makeGame(sfx: sfx);
      await sfx.init();
      game.start();
      game.pause();
      expect(sfx.ambient.paused, isTrue);
      game.toMenu();
      game.start();
      expect(sfx.ambient.paused, isFalse);
      expect(sfx.ambientOn, isTrue);
    });

    test('소리를 불러오는 동안 일시정지하거나 음소거하면 불러온 뒤에도 그 상태를 지킨다', () async {
      final sfx = FakeSfx()..gate = Completer<void>();
      final loading = sfx.init();
      sfx.pauseAmbient();
      sfx.setMuted(true);
      sfx.gate!.complete();
      await loading;
      expect(sfx.ambient.paused, isTrue);
      expect(sfx.ambient.volume, 0);
    });

    test('소리 불러오기에 실패하면 다음 번에 다시 시도한다', () async {
      final sfx = FakeSfx()..failures = 1;
      await sfx.init();
      await sfx.init();
      expect(sfx.loads, 2);
      expect(sfx.ambient.volume, greaterThan(0));
      await sfx.init();
      expect(sfx.loads, 2); // 성공한 뒤에는 다시 불러오지 않습니다.
    });
  });
}
