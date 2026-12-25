// 급류: 장애물 없이 등불만 이어지는 빠른 물살.
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/rapids.dart';
import 'package:river_lantern/sound.dart';

import 'widget_test.dart' show frames, makeGame, quietGame;

class _Heard extends Sfx {
  _Heard() : super(muted: true);
  final names = <String>[];
  @override
  void play(String file, {double volume = 1}) => names.add(file);
}

/// 가장 가까운 등불을 손가락으로 따라갑니다. 손가락은 1초에 강폭 두 배까지만 움직입니다.
void chase(RiverGame g, double dt) {
  final ahead = g.lans.where((l) => l.y < g.boatY + 10);
  if (ahead.isEmpty) return;
  final x = ahead.reduce((a, b) => a.y > b.y ? a : b).x;
  final most = 2 * (g.W - 2 * g.bank) * dt;
  g.aim(g.boatTx + (x - g.boatTx).clamp(-most, most));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('들어가면 빨라지고, 4~7초 뒤 원래 빠르기로 돌아온다', () async {
    for (final at in [20.0, 60.0, 200.0]) {
      final g = await quietGame();
      g.t = at;
      frames(g, 1);
      g.startRapids();
      expect(g.rapids, isNotNull);
      var fast = 0.0, top = 0.0;
      for (var i = 0; i < 60 * 14; i++) {
        g.update(1 / 60);
        if (g.rush > 0) fast += 1 / 60;
        // 급류가 아니었을 때의 빠르기와 견줍니다.
        top = math.max(top, g.speed / math.min(g.diff.max, g.diff.s0 + g.t * g.diff.acc));
      }
      expect(top, closeTo(1.6, .02), reason: 't=$at');
      expect(fast, inInclusiveRange(4, 7), reason: 't=$at');
      expect((g.rush, g.rapids), (0, null));
    }
  });

  test('장애물 없이 등불만 이어지고, 편하게 따라가면 거의 다 모을 수 있다', () async {
    for (final diff in diffs.keys) {
      for (final at in [40.0, 200.0]) {
        final g = await makeGame(seed: 3, width: 390);
        g.setDiff(diff);
        g.start();
        g.untilNext = 1e9;
        g.t = at;
        frames(g, 1);
        g.startRapids();
        g.untilNext = 1e9;
        final all = g.lans.length;
        expect((g.obs.length, all >= 14), (0, true));
        for (var i = 0; i < 60 * 14; i++) {
          chase(g, 1 / 60);
          g.update(1 / 60);
        }
        expect(g.got, greaterThanOrEqualTo(all - 1), reason: '$diff t=$at');
        expect(g.lives.value, maxLives);
      }
    }
  });

  test('물살이 빠른 동안에는 장애물이 배 곁에 오지 않는다', () async {
    var rushed = 0;
    for (final diff in diffs.keys) {
      for (var seed = 0; seed < 4; seed++) {
        final g = await makeGame(seed: seed);
        g.setDiff(diff);
        g.start();
        for (var i = 0; i < 60 * 150; i++) {
          g.inv = 1e9;
          g.update(1 / 60);
          if (g.rush <= 0) continue;
          rushed++;
          for (final o in g.obs) {
            final top = o.isRect ? o.y : o.y - o.r, bottom = o.isRect ? o.y + o.h : o.y + o.r;
            expect(bottom < g.boatY - 30 || top > g.boatY + 14, isTrue, reason: '$diff seed $seed ${o.kind} ${o.y}');
          }
        }
      }
    }
    expect(rushed, greaterThan(0));
  });

  test('150m 뒤부터 가끔 나오고, 구간 이름이 나올 때와 겹치지 않는다', () async {
    for (var seed = 0; seed < 6; seed++) {
      final g = await makeGame(seed: seed);
      g.start();
      final at = <double>[];
      Rapids? last;
      for (var i = 0; i < 60 * 180; i++) {
        g.inv = 1e9;
        final sec = g.secIdx;
        g.update(1 / 60);
        if (g.rapids != null && g.rapids != last) at.add(g.dist);
        last = g.rapids ?? last;
        if (g.secIdx != sec) expect(g.rapids, isNull, reason: '구간이 바뀌는 동안에는 없음');
      }
      expect(at.first, inInclusiveRange(150, 380));
      expect(at.length, inInclusiveRange(2, 6), reason: 'seed $seed $at');
      for (var i = 1; i < at.length; i++) {
        expect(at[i] - at[i - 1], greaterThan(220));
      }
    }
  });

  test('튜토리얼과 편지 연습에는 나오지 않는다', () async {
    final g = await makeGame(seed: 1, saved: {
      'river-lantern-letter1': 5, 'river-lantern-letter1-reply': true, 'river-lantern-reached': 2, //
    });
    g.startPractice();
    for (var i = 0; i < 60 * 40 && g.phase.value == Phase.play; i++) {
      g.inv = 1e9;
      g.update(1 / 60);
      expect(g.rapids, isNull);
    }
    g.startLesson();
    frames(g, 600);
    expect(g.rapids, isNull);
  });

  test('화면 크기가 바뀌면 함께 옮겨지고, 메뉴와 새 판에서는 사라진다', () async {
    final g = await quietGame();
    g.startRapids();
    frames(g, 60);
    final a = g.boatY - g.rapids!.y;
    g.onGameResize(Vector2(700, 900));
    expect(g.boatY - g.rapids!.y, closeTo(a, 1e-6));
    for (var i = 0; i < 600 && g.rush == 0; i++) {
      g.update(1 / 60);
    }
    expect(g.rush, greaterThan(0));
    g.pause();
    g.toMenu();
    expect((g.rapids, g.rush), (null, 0));
    g.start();
    expect((g.rapids, g.rush), (null, 0));
  });

  test('들어갈 때 물소리를 한 번 내고, 끝나면 모은 수를 알려 준다', () async {
    final s = _Heard();
    final g = await makeGame(sfx: s, seed: 2);
    g.start();
    g.untilNext = 1e9;
    g.startRapids();
    g.untilNext = 1e9;
    expect(s.names, isNot(contains('rapids.wav')));
    final said = <String>{};
    for (var i = 0; i < 60 * 14; i++) {
      chase(g, 1 / 60);
      g.update(1 / 60);
      said.addAll(g.popups.map((p) => p.tp.text!.toPlainText()));
    }
    expect(s.names.where((n) => n == 'rapids.wav'), hasLength(1));
    expect(Sfx.files, contains('rapids.wav'));
    expect(said.any((x) => x.startsWith('등불 ') || x == '전부 모았어요!'), isTrue, reason: '$said');
  });
}
