import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/game.dart';
import 'package:river_lantern/letters.dart';
import 'package:river_lantern/sound.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<RiverGame> gameWith([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues(saved);
  return reopen(await Store.open());
}

/// 같은 저장소로 앱을 다시 켠 것처럼 새 게임을 만듭니다.
RiverGame reopen(Store store) {
  final game = RiverGame(store, Sfx(muted: true));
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
}
