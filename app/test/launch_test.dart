// 앱 아이콘과 시작 화면: 시작 화면 흐름, 기기별 배치, 플랫폼 파일이 서로 맞는지 확인합니다.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:river_lantern/launch.dart';

/// PNG 머리말에서 폭, 높이, 색 형식(2: RGB, 6: RGBA)을 읽습니다.
(int, int, int) png(String path) {
  final b = ByteData.sublistView(File(path).readAsBytesSync());
  return (b.getUint32(16), b.getUint32(20), b.getUint8(25));
}

void main() {
  Widget app() => const Text('게임', textDirection: TextDirection.ltr);

  double promptOpacity(WidgetTester t) => t
      .widget<AnimatedOpacity>(find.ancestor(of: find.text('화면을 눌러 시작하세요'), matching: find.byType(AnimatedOpacity)).first)
      .opacity;

  testWidgets('준비가 끝나면 안내 글이 나오고, 눌러야 게임으로 넘어간다', (tester) async {
    final art = (await tester.runAsync(LaunchArt.load))!;
    final ready = Completer<Widget>();
    await tester.pumpWidget(LaunchGate(art: art, load: () => ready.future));
    await tester.pump(const Duration(seconds: 1));
    expect(promptOpacity(tester), 0, reason: '준비 중');
    ready.complete(app());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(promptOpacity(tester), 1);
    // 누르지 않으면 계속 떠 있고, 여러 자세를 오류 없이 그립니다.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.text('게임'), findsNothing);
    await tester.tapAt(const Offset(30, 500));
    await tester.pump();
    expect(find.text('게임'), findsOneWidget);
    expect(find.byType(LaunchScreen), findsOneWidget, reason: '서서히 걷히는 중');
    await tester.pumpAndSettle();
    expect(find.byType(LaunchScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('준비 전에 눌러도 준비되는 대로 넘어가고, 그림을 못 읽어도 시작할 수 있다', (tester) async {
    final ready = Completer<Widget>();
    await tester.pumpWidget(LaunchGate(load: () => ready.future));
    await tester.tap(find.byType(LaunchScreen));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('게임'), findsNothing);
    ready.complete(app());
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('게임'), findsOneWidget);
    expect(find.byType(LaunchScreen), findsNothing);
  });

  testWidgets('엔터로도 시작하고, 화면 읽기에는 버튼 하나로 읽힌다', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(LaunchGate(load: () async => app()));
    await tester.pump();
    await tester.pump();
    expect(find.bySemanticsLabel('강물 등불. 화면을 눌러 시작하세요'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('게임'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('동작 줄이기를 켜면 움직이지 않는다', (tester) async {
    await tester.pumpWidget(const MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: Directionality(textDirection: TextDirection.ltr, child: LaunchScreen(ready: true)),
    ));
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('어느 화면에서도 제목은 등불 위, 안내 글은 물에 비친 빛 아래에 있다', (tester) async {
    final art = (await tester.runAsync(LaunchArt.load))!;
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final size in const [Size(320, 568), Size(393, 852), Size(360, 840), Size(600, 800), Size(1024, 1366), Size(1280, 800)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: LaunchScreen(art: art, ready: true)));
      final title = tester.getRect(find.byType(RawImage));
      final k = LaunchScreen.scaleFor(size);
      double y(double art) => size.height / 2 + (art - launchSize.height / 2) * k;
      final prompt = tester.getRect(find.text('화면을 눌러 시작하세요'));
      // 등불 꼭대기는 733, 가장 아래 금빛 반사는 1241. 배는 launchBob만큼 오르내립니다.
      final lanternTop = y(733 - launchBob);
      expect(prompt.top, greaterThan(y(1241 + launchBob * launchWaterFollow)), reason: '$size');
      expect(prompt.bottom, lessThan(size.height - 24), reason: '$size');
      expect(title.center.dx, closeTo(size.width / 2, .5), reason: '$size');
      expect(title.left, greaterThan(0), reason: '$size');
      expect(title.bottom, lessThan(lanternTop), reason: '$size');
    }
    art.dispose();
  });

  test('아이폰 아이콘은 목록의 크기와 맞고 투명하지 않다', () {
    const dir = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    final images = jsonDecode(File('$dir/Contents.json').readAsStringSync())['images'] as List;
    for (final e in images) {
      final px = (double.parse((e['size'] as String).split('x').first) * int.parse((e['scale'] as String)[0])).round();
      expect(png('$dir/${e['filename']}'), (px, px, 2), reason: '${e['filename']}');
    }
  });

  test('시작 화면 그림이 모두 있고, 남색이 앱·안드로이드·웹에서 같다', () {
    const ios = 'ios/Runner';
    final board = File('$ios/Base.lproj/LaunchScreen.storyboard').readAsStringSync();
    for (final m in RegExp(r'image="(\w+)"').allMatches(board)) {
      final set = '$ios/Assets.xcassets/${m[1]}.imageset';
      final images = jsonDecode(File('$set/Contents.json').readAsStringSync())['images'] as List;
      for (final e in images) {
        expect(File('$set/${e['filename']}').existsSync(), isTrue, reason: '${e['filename']}');
      }
    }
    final hex = '#${(launchNavy.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    for (final f in ['android/app/src/main/res/values/colors.xml', 'web/index.html', 'web/manifest.json']) {
      expect(File(f).readAsStringSync(), contains(hex), reason: f);
    }
  });
}
