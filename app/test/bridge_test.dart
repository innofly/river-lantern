// 다리 그림이 부딪히는 자리와 맞는지, 등불과 문양을 가리지 않는지 확인합니다.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/art.dart';
import 'package:river_lantern/bridge.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/letters.dart';
import 'package:river_lantern/level.dart';
import 'package:river_lantern/scene.dart' show lanternDrawH;
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

final bridge = patterns.firstWhere((p) => p.name == '돌다리');

/// 작은 폰, 아이폰, 큰 폰, 펼친 폴더블, 태블릿의 폭.
const widths = [320.0, 390.0, 430.0, 600.0, 820.0, 1024.0];

Future<RiverGame> open(double w, {double h = 760, Art? art}) async {
  SharedPreferences.setMockInitialValues({'river-lantern-tutorial': true});
  final g = RiverGame(await Store.open(), Sfx(muted: true), art: art, seed: 4)..onGameResize(Vector2(w, h));
  g.start();
  g.untilNext = 1e9;
  return g;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('그려지는 기둥 자리가 부딪히는 자리와 모든 화면 폭에서 같다', () async {
    for (final w in widths) {
      final g = await open(w);
      g.spawnPattern(bridge);
      final d = g.decks.single, span = BridgeSpan(g.W, g.bank);
      final hit = [for (final o in g.obs) if (o.kind == Kind.pillar) o]..sort((a, b) => a.x.compareTo(b.x));
      expect(hit.length, 3);
      for (var i = 0; i < 3; i++) {
        expect(span.piers[i], closeTo(hit[i].x + hit[i].w / 2, .5), reason: '폭 $w, 기둥 $i');
      }
      // 물에 닿는 밑동이 판정 끝과 비슷한 높이이고, 굵기도 판정과 크게 다르지 않습니다.
      expect(d.y + pierBase, closeTo(hit.first.y + hit.first.h, 4));
      expect(span.pierWidth, inInclusiveRange(20, 26 * 1.7), reason: '폭 $w');
    }
  });

  test('다리가 떠 있을 때 화면 크기가 바뀌어도 기둥 그림과 부딪히는 자리가 같다', () async {
    for (final (from, to) in [(390.0, 820.0), (820.0, 390.0), (320.0, 1024.0)]) {
      final g = await open(from);
      g.spawnPattern(bridge);
      g.onGameResize(Vector2(to, 760));
      final span = BridgeSpan(g.W, g.bank);
      final hit = [for (final o in g.obs) if (o.kind == Kind.pillar) o]..sort((a, b) => a.x.compareTo(b.x));
      expect(hit.length, 3);
      for (var i = 0; i < 3; i++) {
        expect(span.piers[i], closeTo(hit[i].x + hit[i].w / 2, .5), reason: '$from → $to, 기둥 $i');
      }
    }
  });

  test('등불은 아치 안에, 문양은 등불 아래에 겹치지 않게 놓인다', () async {
    for (final w in widths) {
      final g = await open(w);
      g.spawnPattern(bridge);
      final d = g.decks.single, span = BridgeSpan(g.W, g.bank);
      for (final l in g.lans) {
        for (final x in [l.base - 8, l.base, l.base + 8]) {
          expect(l.y - lanternDrawH / 2, greaterThan(d.y + span.archTop(x) - 4), reason: '폭 $w');
        }
        expect(g.gateY(d) - 19, greaterThan(l.y + lanternDrawH / 2), reason: '폭 $w');
      }
    }
  });

  test('다리와 등불은 화면 밖에서 나타난다', () async {
    final g = await open(390);
    g.spawnPattern(bridge);
    expect(g.decks.single.y + pierBase + 10, lessThan(0));
    for (final l in g.lans) {
      expect(l.y + lanternDrawH / 2, lessThan(-10));
    }
  });

  testWidgets('세 구간 모두 다리가 등불을 가리지 않고, 기둥은 부딪힌 뒤에도 남는다', (t) async {
    final art = (await t.runAsync(Art.load))!;
    for (final (look, dist) in [(0, 1150.0), (1, 1530.0), (2, 1930.0)]) {
      final g = await open(390, art: art);
      g.dist = dist;
      for (var i = 0; i < 240; i++) {
        g.update(1 / 60);
      }
      g.spawnPattern(bridge, mirror: false);
      final d = g.decks.single;
      expect(d.look, look);
      final dy = 260 - d.y;
      d.y += dy;
      for (final o in g.obs) {
        o.y += dy;
      }
      for (final l in g.lans) {
        l.y += dy;
      }
      Future<ByteDataView> shot() async {
        final rec = ui.PictureRecorder();
        g.render(ui.Canvas(rec));
        final data = await t.runAsync(() async => (await (await rec.endRecording().toImage(390, 760)).toByteData())!);
        return ByteDataView((x, y) => data!.getUint32((y * 390 + x) * 4));
      }

      final withDeck = await shot();
      // 가운데 기둥 밑동의 색. 기둥에 부딪혀 판정이 사라져도 그림은 그대로입니다.
      final px = g.W ~/ 2, py = (d.y + pierBase - 8).round();
      final pier = withDeck.at(px, py);
      g.obs.clear();
      expect((await shot()).at(px, py), pier, reason: '구간 $look');
      final lans = g.lans.toList();
      g.decks.clear();
      final noDeck = await shot();
      expect(noDeck.at(px, py), isNot(pier), reason: '구간 $look');
      for (final l in lans) {
        for (final oy in [-9, 0, 9]) {
          expect(withDeck.at(l.x.round(), l.y.round() + oy), noDeck.at(l.x.round(), l.y.round() + oy), reason: '구간 $look');
        }
      }
    }
  });

  testWidgets('기둥 옆을 지날 때 배가 가로로 잘려 보이지 않는다', (t) async {
    final art = (await t.runAsync(Art.load))!;
    for (final w in [390.0, 1024.0]) {
      final g = await open(w, art: art);
      g.flies = [];
      g.dist = 1150;
      g.update(1 / 60);
      g.spawnPattern(bridge, mirror: false);
      g.obs.clear();
      g.lans.clear();
      final d = g.decks.single, span = BridgeSpan(g.W, g.bank);
      // 배 밑이 기둥 밑동보다 위에 있으면 기둥이 배를 덮습니다.
      for (final up in [2.0, 10.0, 18.0]) {
        d.y = g.boatY + 12 - pierBase + up;
        Future<ByteDataView> shot(double x) async {
          g.boatX = g.boatTx = x;
          final rec = ui.PictureRecorder();
          g.render(ui.Canvas(rec));
          final data = await t.runAsync(() async => (await (await rec.endRecording().toImage(w.toInt(), 760)).toByteData())!);
          return ByteDataView((x, y) => data!.getUint32((y * w.toInt() + x) * 4));
        }

        final near = await shot(span.piers[1] - 24), far = await shot(span.piers[0] + 60);
        for (var y = (d.y + 20).round(); y < d.y + pierBase - 3; y += 2) {
          final x = span.piers[1].round() - 4;
          expect(near.at(x, y), far.at(x, y), reason: '폭 $w, 다리에서 ${y - d.y}');
        }
      }
    }
  });

  test('다리를 가리키는 안내는 축제의 나무다리에도 맞는 말을 쓴다', () {
    final l = letters[2];
    for (final s in [l.howTo, l.need, for (final f in ['lib/game.dart', 'lib/main.dart']) ...shown(f)]) {
      expect(s, isNot(contains('돌다리')));
    }
  });
}

/// 소스에서 화면에 나오는 글(두 낱말 이상의 따옴표 글)만 고릅니다.
Iterable<String> shown(String file) => File(file)
    .readAsLinesSync()
    .where((l) => !l.trimLeft().startsWith('//'))
    .expand((l) => RegExp(r"'([^']* [^']*)'").allMatches(l).map((m) => m[1]!));

class ByteDataView {
  ByteDataView(this.at);
  final int Function(int x, int y) at;
}
