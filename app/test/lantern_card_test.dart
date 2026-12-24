// 등불 엽서: 그림 만들기, 보내기 결과 안내, 화면 크기별 배치.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:river_lantern/lantern_card.dart';
import 'package:river_lantern/launch.dart';
import 'package:river_lantern/main.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> fonts() async {
  for (final (f, file) in [('Jua', 'Jua-Regular'), ('GowunDodum', 'GowunDodum-Regular')]) {
    await (FontLoader(f)..addFont(rootBundle.load('assets/fonts/$file.ttf'))).load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('문구마다 1080×1350 그림이 만들어지고 서로 다르다. 원화가 없어도 만들어진다', (tester) async {
    await tester.runAsync(() async {
      await fonts();
      final art = await LaunchArt.load();
      final out = Platform.environment['CARD_OUT'];
      final seen = <int>{};
      for (final a in [art, null]) {
        for (final (i, s) in cardPhrases.indexed) {
          final png = await renderLanternCard(a, s);
          final img = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
          expect((img.width, img.height), (1080, 1350));
          // 메신저로 보내기에 무겁지 않게
          expect(png.length, lessThan(3 * 1024 * 1024));
          expect(seen.add(Object.hashAll(png)), isTrue);
          if (out != null) File('$out/card${a == null ? 'x' : ''}$i.png').writeAsBytesSync(png);
        }
      }
      art.dispose();
    });
  });

  test('문구는 두 줄 이내이고 엽서 폭에 들어가며, 답을 재촉하지 않는다', () async {
    await fonts();
    for (final s in cardPhrases) {
      expect(s.split('\n').length, lessThanOrEqualTo(2));
      final tp = TextPainter(
          text: TextSpan(text: s, style: const TextStyle(fontFamily: 'Jua', fontSize: 62)), textDirection: TextDirection.ltr)
        ..layout();
      expect(tp.width, lessThan(cardSize.width - 200), reason: s);
      expect(s, isNot(matches(RegExp('답장|기다릴|왜|빨리|꼭'))));
    }
  });

  test('아이폰에서 사진에 저장할 때 필요한 안내 문구가 있다', () {
    // 이 문구가 없으면 공유 창에서 '이미지 저장'을 누를 때 앱이 꺼집니다.
    expect(File('ios/Runner/Info.plist').readAsStringSync(), contains('NSPhotoLibraryAddUsageDescription'));
  });

  testWidgets('메뉴에서 열어 고르고 보낸다. 결과에 맞는 안내가 나오고, 취소하면 아무 말도 하지 않는다', (tester) async {
    await tester.runAsync(fonts);
    final results = <Object>[CardSent.sent, CardSent.cancelled, CardSent.saved, Exception('no')];
    final sent = <(int, Rect)>[];
    await tester.pumpWidget(MaterialApp(
        theme: ThemeData(fontFamily: 'GowunDodum'),
        home: LanternCardPage(
            load: () async => null,
            send: (png, at) async {
              sent.add((Object.hashAll(png), at));
              final r = results.removeAt(0);
              return r is CardSent ? r : throw r;
            })));
    await tester.pump();
    Future<void> send() async {
      final n = sent.length, list = tester.getRect(find.byType(SingleChildScrollView));
      await tester.tap(find.text('엽서 보내기'));
      for (var i = 0; i < 50 && sent.length == n; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      await tester.pump();
      expect(tester.getRect(find.byType(SingleChildScrollView)), list, reason: '안내가 나와도 문구 목록이 밀리지 않음');
    }

    const notes = ['등불이 흘러가고 있어요.', '공유 창을 열 수 없어 그림 파일로 저장했어요.', '공유 창을 열지 못했어요. 다시 눌러 주세요.'];
    void only(String? note) {
      for (final n in notes) {
        expect(find.text(n), n == note ? findsOneWidget : findsNothing);
      }
    }

    await send();
    only(notes[0]);
    await tester.ensureVisible(find.text('인연이 되어 주어 고마워요.'));
    await tester.tap(find.text('인연이 되어 주어 고마워요.'));
    await tester.pump();
    only(null);
    await send();
    only(null);
    await send();
    only(notes[1]);
    await send();
    only(notes[2]);
    expect(sent.length, 4);
    expect(sent[0].$1, isNot(sent[1].$1), reason: '고른 문구의 그림을 보냄');
    expect(sent[1].$1, sent[2].$1);
    expect(sent[0].$2, tester.getRect(find.byType(FilledButton)));
  });

  testWidgets('보내는 동안 두 번 눌러도 한 번만 보내고, 중간에 나가도 오류가 없다', (tester) async {
    final done = Completer<CardSent>();
    var n = 0;
    final art = await tester.runAsync(LaunchArt.load);
    await tester.pumpWidget(MaterialApp(
        home: LanternCardPage(
            load: () async => art,
            send: (_, _) {
              n++;
              return done.future;
            })));
    await tester.pump();
    await tester.tap(find.text('엽서 보내기'));
    await tester.tap(find.text('엽서 보내기'), warnIfMissed: false);
    await tester.pump();
    for (var i = 0; i < 20 && n == 0; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    }
    await tester.tap(find.text('엽서 보내기'), warnIfMissed: false);
    expect(n, 1);
    await tester.pumpWidget(const SizedBox());
    done.complete(CardSent.sent);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(art!.images.first.debugDisposed, isTrue);
  });

  for (final size in const [Size(344, 882), Size(360, 780), Size(375, 667), Size(393, 852), Size(673, 841), Size(800, 1280)]) {
    testWidgets('$size: 메뉴에서 열고 돌아온다. 큰 글자에서도 넘치지 않고 버튼이 늘 보인다', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.runAsync(fonts);
      SharedPreferences.setMockInitialValues({'river-lantern-tutorial': true});
      final store = await Store.open();
      for (final scale in [1.0, 2.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pumpWidget(RiverApp(key: ValueKey(scale), store: store));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.ensureVisible(find.text('등불 엽서'));
        await tester.pump();
        await tester.tap(find.text('등불 엽서'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
        expect(find.byType(LanternCardPage), findsOneWidget);
        final screen = Offset.zero & size;
        for (final t in ['엽서 보내기', '돌아가기']) {
          final r = tester.getRect(find.text(t));
          expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight), isTrue, reason: t);
        }
        await tester.ensureVisible(find.text(cardPhrases.last.replaceAll('\n', ' ')));
        await tester.tap(find.text('돌아가기'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        expect(find.byType(LanternCardPage), findsNothing);
        expect(find.text('시작하기'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
