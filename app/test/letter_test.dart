import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/art.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/letters.dart';
import 'package:river_lantern/level.dart';
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<RiverGame> gameWith([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues(saved);
  return reopen(await Store.open());
}

/// 같은 저장소로 앱을 다시 켠 것처럼 새 게임을 만듭니다.
RiverGame reopen(Store store, {Art? art}) {
  final game = RiverGame(store, Sfx(muted: true), art: art);
  game.onGameResize(Vector2(390, 660));
  return game;
}

/// 배 바로 앞에 등불을 놓아 [n]개를 모읍니다. 연속 수집이 끊기지 않게 한 개씩 바로 모읍니다.
void collect(RiverGame game, int n) {
  for (var i = 0; i < n; i++) {
    game.lans = [Lantern(game.boatX, game.boatY - 2, 0)];
    game.update(1 / 60);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('편지를 채우는 중이면 판의 첫 패턴은 등불 다섯 개가 내려오는 등불 사선', () async {
    final game = await gameWith();
    game.start();
    game.untilNext = 0;
    game.update(1 / 60);
    expect(game.lastPattern, '등불 사선');
    expect(game.lans.length, 5);
  });

  test('등불 세 개만 모으고 끝나도 진행도가 남고, 다음 판에 두 개를 더 모으면 창문에 별이 켜진다', () async {
    final game = await gameWith();
    game.start();
    game.untilNext = 1e9;
    collect(game, 3);
    expect(game.stars.value, 3);
    expect(game.letterDone, isFalse);

    // 앱을 다시 켜도 세 꼭짓점이 켜진 채로 시작합니다.
    final next = reopen(game.store);
    expect(next.stars.value, 3);
    next.start();
    next.untilNext = 1e9;
    collect(next, 2);
    expect(next.letterDone, isTrue);
    expect(next.letterJustDone, isTrue);
    expect(next.replyPending, isTrue);
    expect(next.starFly, isNotNull);
    // 별빛이 날아가 닿으면 창문이 켜집니다.
    for (var i = 0; i < 120; i++) {
      next.update(1 / 60);
    }
    expect(next.starFly, isNull);
    expect(next.houseLight, 1);
  });

  test('편지를 완성해도 등불 점수는 기존 계산 그대로다(다섯 개 연속이면 60점)', () async {
    final game = await gameWith();
    game.start();
    game.untilNext = 1e9;
    collect(game, 5);
    expect(game.letterDone, isTrue);
    expect(game.bonus, 60);
  });

  test('완성한 뒤에는 등불이 별로 세어지지 않고, 첫 패턴도 정해지지 않는다', () async {
    final game = await gameWith({'river-lantern-letter1': 5});
    game.start();
    game.untilNext = 1e9;
    collect(game, 3);
    expect(game.stars.value, 5);
    expect(game.store.letterStars, 5);
    expect(game.letterJustDone, isFalse);
  });

  test('답장은 한 번만 오고, 읽으면 별 편지호 장식을 받아 바로 단다', () async {
    final game = await gameWith({'river-lantern-letter1': 5});
    expect(game.replyPending, isTrue);
    game.setDeco(decoStar); // 답장 전에는 달 수 없음
    expect(game.deco.value, '');

    game.readReply();
    expect(game.replyPending, isFalse);
    expect(game.deco.value, decoStar);
    game.setDeco('');
    game.readReply(); // 다시 읽어도 장식이 다시 달리지 않음
    expect(game.deco.value, '');

    final again = reopen(game.store);
    expect(again.replyPending, isFalse);
    expect(again.deco.value, '');
    again.setDeco(decoStar);
    expect(reopen(game.store).deco.value, decoStar);
  });

  test('별을 단 다음 판에는 집 앞에서 창문이 두 번 깜박인다', () async {
    final game = await gameWith({'river-lantern-letter1': 5, 'river-lantern-letter1-reply': true});
    game.start();
    game.untilNext = 1e9;
    expect(game.houseLight, 1);
    expect(game.houseBlink, lessThan(0));
    game.dist = houseMeters - 2;
    game.update(1 / 60);
    expect(game.housePos(), isNotNull);
    expect(game.houseBlink, greaterThanOrEqualTo(0));
    // 깜박이는 동안 창문 밝기가 꺼졌다 켜집니다.
    final glows = <double>[];
    for (var i = 0; i < 80; i++) {
      game.update(1 / 60);
      glows.add(game.windowGlow);
    }
    expect(glows.where((g) => g < .5), isNotEmpty);
    expect(glows.last, 1);
  });

  test('별을 달기 전에는 집 앞을 지나도 깜박이지 않는다', () async {
    final game = await gameWith();
    game.start();
    game.untilNext = 1e9;
    game.dist = houseMeters - 2;
    game.update(1 / 60);
    expect(game.housePos(), isNotNull);
    expect(game.houseBlink, lessThan(0));
    expect(game.windowGlow, 0);
  });

  test('일시정지 중에 그만둬도 모은 별은 남는다', () async {
    final game = await gameWith();
    game.start();
    game.untilNext = 1e9;
    collect(game, 2);
    game.pause();
    game.toMenu();
    expect(reopen(game.store).stars.value, 2);
  });

  test('집이 화면에 있을 때 완성하면, 별은 흘러가는 집의 창문을 따라가 별 자리에 내려앉는다', () async {
    final game = await gameWith({'flutter.river-lantern-letter1': firstLetter.goal - 1});
    game.start();
    game.untilNext = 1e9;
    game.dist = 40; // 집이 배 조금 앞(약 225px 위)에 보이는 거리
    collect(game, 1);
    const landing = Offset(0, (houseStarY - houseWindowY) * houseDrawW / houseArtW);
    Offset? last;
    for (var i = 0; i < 120 && game.starFly != null; i++) {
      game.update(1 / 60);
      final f = game.starFly;
      if (f == null) break;
      expect(f.to, game.housePos()! + landing);
      last = f.pos;
    }
    expect(game.starFly, isNull);
    // 마지막으로 그린 별은 그때의 별 자리에서 한 프레임 이동 거리 안에 있습니다.
    expect((last! - (game.housePos()! + landing)).distance, lessThan(game.speed / 60 + 1));
    // 코드 그림에서는 창이 0.5초에 걸쳐 켜지기 시작합니다(그림이 있으면 바로 켜진 집으로 바뀜).
    expect(game.houseLight, greaterThan(0));
  });

  testWidgets('그림으로 집과 날아가는 별, 깜박임, 돛의 별을 오류 없이 그린다', (tester) async {
    final art = (await tester.runAsync(Art.load))!;
    SharedPreferences.setMockInitialValues({'flutter.river-lantern-letter1': firstLetter.goal - 1});
    final store = await Store.open();
    void draw(RiverGame g) {
      final rec = ui.PictureRecorder();
      g.render(ui.Canvas(rec));
      rec.endRecording().dispose();
    }

    final game = reopen(store, art: art)..start();
    game.untilNext = 1e9;
    game.dist = 40;
    collect(game, 1);
    for (var i = 0; i < 90; i++) {
      game.update(1 / 60);
      draw(game);
    }
    expect(game.houseLight, 1);

    // 다음 판: 답장을 읽고 돛에 별을 단 채, 집 앞에서 창문이 깜박입니다.
    game.readReply();
    final next = reopen(store, art: art)..start();
    next.untilNext = 1e9;
    expect(next.deco.value, decoStar);
    next.dist = 40;
    for (var i = 0; i < 120; i++) {
      next.update(1 / 60);
      draw(next);
    }
    expect(next.houseBlink, greaterThan(0));
  });

  // ---------- 두 번째 편지: 소리를 잃어버린 풍경 ----------

  /// 첫 편지를 끝내고 답장까지 읽은 저장 상태.
  const afterFirst = {'flutter.river-lantern-letter1': 5, 'flutter.river-lantern-letter1-reply': true};

  /// 등불이 들어 있는 패턴(방울 등불 확인용).
  final withLanterns = patterns.firstWhere((p) => p.items.where((it) => it.type == ItemType.lantern).length >= 2);

  /// 연꽃 못 구간으로 옮깁니다.
  void toPond(RiverGame g, [double m = 310]) {
    g.dist = m;
    g.update(1 / 60);
    expect(g.section.name, '연꽃 못');
  }

  List<Lantern> bellsOn(RiverGame g) => g.lans.where((l) => l.bell >= 0).toList();

  test('첫 편지의 답장을 읽기 전에는 두 번째 편지가 오지 않고, 연꽃 못에도 방울 등불이 없다', () async {
    final game = await gameWith({'flutter.river-lantern-letter1': 5});
    expect(game.activeLetter, isNull);
    expect(game.pendingReply, 0);
    expect(game.isOpen(1), isFalse);
    game.start();
    game.untilNext = 1e9;
    toPond(game);
    game.spawnPattern(withLanterns);
    expect(bellsOn(game), isEmpty);
  });

  test('답장을 읽으면 두 번째 편지가 오고, 방울 등불은 연꽃 못에서만 하나씩 나온다', () async {
    final game = await gameWith(afterFirst);
    expect(game.activeLetter, 1);
    game.start();
    expect(game.runLetter, 1);
    game.untilNext = 1e9;
    game.spawnPattern(withLanterns);
    expect(bellsOn(game), isEmpty, reason: '달빛 갈대밭에는 방울 등불이 없음');
    game.lans = [];
    toPond(game);
    game.spawnPattern(withLanterns);
    final b = bellsOn(game);
    expect(b, hasLength(1));
    expect(b.single.bell, 0);
    // 배가 가장 먼저 만나는(가장 아래) 등불에 답니다.
    expect(b.single.y, game.lans.map((l) => l.y).reduce((a, c) => a > c ? a : c));
    // 화면에 방울 등불이 있으면 더 내보내지 않습니다.
    game.dist += 40;
    game.spawnPattern(withLanterns);
    expect(bellsOn(game), hasLength(1));
  });

  test('방울 등불을 모으면 다음 음으로 넘어가 저장되고, 놓친 음은 조금 뒤 같은 음으로 다시 나온다', () async {
    final game = await gameWith(afterFirst);
    game.start();
    game.untilNext = 1e9;
    toPond(game);
    game.lans = [Lantern(game.boatX, game.boatY - 2, 0)..bell = 0];
    game.update(1 / 60);
    expect(game.bells.value, 1);
    expect(reopen(game.store).bells.value, 1);
    expect(game.chimeRings, isNotEmpty);

    // 다음 음(1)의 방울 등불이 나왔지만 놓침 → 같은 거리 안에서는 다시 나오지 않음 → 조금 더 가면 같은 음으로 다시 나옴
    game.dist += bellGapMeters;
    game.spawnPattern(withLanterns);
    expect(bellsOn(game).single.bell, 1);
    for (final l in game.lans) {
      l.y = game.H + 100;
    }
    game.update(1 / 60);
    expect(game.lans, isEmpty);
    game.spawnPattern(withLanterns);
    expect(bellsOn(game), isEmpty);
    game.lans = [];
    game.dist += bellGapMeters;
    game.spawnPattern(withLanterns);
    expect(bellsOn(game).single.bell, 1);
    expect(game.bells.value, 1);
  });

  test('세 음을 모두 찾으면 완성되고, 답장은 한 번만 오며 뱃머리 방울을 단다', () async {
    final game = await gameWith({...afterFirst, 'flutter.river-lantern-letter2': 2, 'flutter.river-lantern-deco': decoStar});
    expect(game.decoChoices, [decoStar]);
    game.setDeco(decoBell);
    expect(game.deco.value, decoStar, reason: '답장을 읽기 전에는 방울을 달 수 없음');
    game.start();
    game.untilNext = 1e9;
    toPond(game);
    final score0 = game.score.value;
    game.lans = [Lantern(game.boatX, game.boatY - 2, 0)..bell = 2];
    game.update(1 / 60);
    expect(game.isDone(1), isTrue);
    expect(game.justDone(1), isTrue);
    expect(game.pendingReply, 1);
    expect(game.activeLetter, isNull);
    // 점수는 보통 등불과 같습니다.
    expect(game.score.value - score0, lessThanOrEqualTo(10 + 1));
    game.readReply();
    expect(game.deco.value, decoBell);
    expect(game.decoChoices, [decoStar, decoBell]);
    expect(game.pendingReply, isNull);
    game.setDeco(decoStar);
    game.readReply();
    expect(game.deco.value, decoStar, reason: '답장은 한 번만');
    // 다 끝난 뒤에는 방울 등불이 나오지 않습니다.
    game.lans = [];
    game.dist += 40;
    game.spawnPattern(withLanterns);
    expect(bellsOn(game), isEmpty);
  });

  test('소리를 되찾은 풍경은 연꽃 못 어귀를 지날 때 한 번 울리고, 되찾기 전에는 조용하다', () async {
    Future<double?> pass(Map<String, Object> saved) async {
      final game = await gameWith(saved);
      game.start();
      game.untilNext = 1e9;
      toPond(game, sectionStarts[1]);
      expect(game.chimePos(), isNotNull);
      double? startedAt;
      for (var i = 0; i < 600; i++) {
        game.update(1 / 60);
        if (game.chimeRing >= 0 && startedAt == null) startedAt = game.t;
        // 한 번 울리기 시작하면 다시 0으로 돌아가지 않습니다.
        if (startedAt != null) expect(game.chimeRing, closeTo(game.t - startedAt, .05));
      }
      return startedAt;
    }

    expect(await pass(afterFirst), isNull);
    expect(await pass({...afterFirst, 'flutter.river-lantern-letter2': 3, 'flutter.river-lantern-letter2-reply': true}),
        isNotNull);
  });

  test('뱃머리 방울은 급하게 방향을 바꾸면 흔들렸다가 잦아든다', () async {
    final game = await gameWith();
    game.start();
    game.untilNext = 1e9;
    var most = 0.0;
    game.boatTx = game.W - 60;
    for (var i = 0; i < 30; i++) {
      game.update(1 / 60);
      most = most > game.bellAng.abs() ? most : game.bellAng.abs();
    }
    expect(most, greaterThan(.1));
    for (var i = 0; i < 300; i++) {
      game.update(1 / 60);
    }
    expect(game.bellAng.abs(), lessThan(.01));
  });
}
