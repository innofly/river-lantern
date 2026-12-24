// 앱 아이콘과 시작 화면: 준비 화면 흐름, 기기별 배치, 플랫폼 파일이 서로 맞는지 확인합니다.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

  testWidgets('준비가 끝나고 최소 시간이 지나면 풍경이 걷히고 게임이 보인다', (tester) async {
    final art = (await tester.runAsync(LaunchArt.load))!;
    final ready = Completer<Widget>();
    await tester.pumpWidget(LaunchGate(art: art, load: () => ready.future));
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(LaunchScreen), findsOneWidget);
    expect(find.text('게임'), findsNothing);
    ready.complete(app());
    await tester.pump();
    await tester.pump();
    expect(find.text('게임'), findsOneWidget);
    expect(find.byType(LaunchScreen), findsOneWidget, reason: '서서히 걷히는 중');
    await tester.pumpAndSettle();
    expect(find.byType(LaunchScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('준비가 바로 끝나도 최소 시간은 보여 주고, 그림을 못 읽어도 게임으로 넘어간다', (tester) async {
    await tester.pumpWidget(LaunchGate(load: () async => app()));
    await tester.pump(LaunchGate.atLeast - const Duration(milliseconds: 50));
    expect(find.text('게임'), findsNothing);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle();
    expect(find.text('게임'), findsOneWidget);
    expect(find.byType(LaunchScreen), findsNothing);
  });

  testWidgets('제목은 어느 화면에서도 가운데에 있고 등불(그림 높이의 45%)과 겹치지 않는다', (tester) async {
    final art = (await tester.runAsync(LaunchArt.load))!;
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final size in const [Size(320, 568), Size(393, 852), Size(360, 840), Size(600, 800), Size(1024, 1366), Size(1280, 800)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: LaunchScreen(art: art)));
      final title = tester.getRect(find.byType(RawImage).last);
      final riverH = size.width > size.height * .8
          ? size.height
          : [size.height, size.width * art.river.height / art.river.width].reduce((a, b) => a > b ? a : b);
      final lanternTop = size.height / 2 - riverH * .05;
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
