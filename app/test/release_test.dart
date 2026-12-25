// 출시 준비: 글꼴에 필요한 글자가 다 있는지, 라이선스와 개인정보 처리방침, 한국어 설정.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:river_lantern/main.dart';
import 'package:river_lantern/privacy.dart';
import 'package:river_lantern/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show FakeSfx;

/// 글꼴 파일에 들어 있는 글자들(cmap 표의 4번과 12번 형식).
Set<int> glyphsOf(String path) {
  final d = ByteData.sublistView(File(path).readAsBytesSync());
  int? cmap;
  for (var i = 0; i < d.getUint16(4); i++) {
    final at = 12 + 16 * i;
    if (d.getUint32(at) == 0x636D6170) cmap = d.getUint32(at + 8);
  }
  final out = <int>{};
  for (var i = 0; i < d.getUint16(cmap! + 2); i++) {
    final t = cmap + d.getUint32(cmap + 4 + 8 * i + 4);
    switch (d.getUint16(t)) {
      case 4:
        final n = d.getUint16(t + 6) ~/ 2;
        for (var s = 0; s < n; s++) {
          final end = d.getUint16(t + 14 + 2 * s), start = d.getUint16(t + 16 + 2 * n + 2 * s);
          if (start == 0xFFFF) continue;
          out.addAll([for (var c = start; c <= end; c++) c]);
        }
      case 12:
        for (var g = 0; g < d.getUint32(t + 12); g++) {
          final at = t + 16 + 12 * g;
          out.addAll([for (var c = d.getUint32(at); c <= d.getUint32(at + 4); c++) c]);
        }
    }
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const gowun = 'assets/fonts/GowunDodum-Regular.ttf', jua = 'assets/fonts/Jua-Regular.ttf';

  group('글꼴', () {
    test('두 글꼴이 합쳐 1.5MB를 넘지 않는다', () {
      expect(File(gowun).lengthSync() + File(jua).lengthSync(), lessThan(1500 * 1000));
    });

    test('앱에 쓰는 글자가 글꼴에 모두 있다(없으면 python3 tool/make_fonts.py 실행)', () {
      final used = {
        for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
          if (f.path.endsWith('.dart')) ...f.readAsStringSync().runes.where((c) => c > 0x1F),
      };
      String show(Iterable<int> c) => String.fromCharCodes(c);
      expect(show(used.difference(glyphsOf(gowun))), '');
      // 제목 글꼴에 원래 없는 기호는 본문 글꼴로 그립니다(fontFamilyFallback).
      expect(show(used.difference(glyphsOf(jua)).where((c) => c >= 0xAC00 && c <= 0xD7A3 || c < 0x7F && c != 0x60)), '');
    });
  });

  Future<void> open(WidgetTester t, {Size size = const Size(393, 852)}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'river-lantern-tutorial': true});
    await t.pumpWidget(RiverApp(store: await Store.open(), sfx: FakeSfx(muted: true)));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.text('설정'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  /// 창이 겹쳐 있으면 맨 위의 것을 누릅니다.
  Future<void> tap(WidgetTester t, String text) async {
    await t.ensureVisible(find.text(text).last);
    await t.pump();
    await t.tap(find.text(text).last);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets('설정에서 개인정보 처리방침 전체를 읽고 닫을 수 있다', (t) async {
    for (final size in const [Size(393, 852), Size(320, 568)]) {
      await open(t, size: size);
      await tap(t, '개인정보 처리방침');
      expect(privacySections, isNotEmpty);
      for (final (title, body) in privacySections) {
        expect(find.text(title), findsOneWidget);
        expect(find.bySemanticsLabel(body), findsOneWidget);
      }
      expect(t.takeException(), isNull);
      await tap(t, '닫기');
      expect(find.text(privacySections.first.$1), findsNothing);
      expect(find.text('배경음'), findsOneWidget, reason: '설정으로 돌아옴');
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('설정에서 라이선스 화면을 한국어로 연다', (t) async {
    await open(t);
    await tap(t, '라이선스');
    expect(find.byType(LicensePage), findsOneWidget);
    expect(MaterialLocalizations.of(t.element(find.byType(LicensePage))).backButtonTooltip, '뒤로');
    expect(find.text('강물 등불'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  test('라이선스 목록에 두 글꼴의 저작권과 OFL 전문이 있다', () async {
    registerFontLicenses();
    final fonts = <String, String>{};
    await for (final l in LicenseRegistry.licenses) {
      for (final p in l.packages.where((p) => p.startsWith('글꼴'))) {
        fonts[p] = l.paragraphs.map((p) => p.text).join(' ');
      }
    }
    expect(fonts.keys, unorderedEquals(['글꼴 Jua', '글꼴 Gowun Dodum']));
    expect(fonts['글꼴 Jua'], allOf(contains('The BM JUA Project Authors'), contains('SIL OPEN FONT LICENSE')));
    expect(fonts['글꼴 Gowun Dodum'], allOf(contains('The Gowun Dodum Project Authors'), contains('SIL OPEN FONT LICENSE')));
  });

  test('화면에 보이는 버전이 pubspec.yaml과 같다', () {
    final v = RegExp(r'^version: ([\d.]+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(appVersion, v);
  });

  testWidgets('처리방침과 라이선스는 큰 글자 설정을 두 배까지 따르고, 소제목은 화면 읽기에서 제목이 된다', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await open(t, size: const Size(320, 568));
    await tap(t, '개인정보 처리방침');
    final title = find.text(privacySections.first.$1);
    double scale(Finder f) => MediaQuery.textScalerOf(t.element(f)).scale(10) / 10;
    expect(scale(title), 2);
    final node = t.getSemantics(title);
    expect((node.label, node.flagsCollection.isHeader), (privacySections.first.$1, true));
    expect(t.takeException(), isNull);
    // Android 뒤로 가기는 처리방침만 닫습니다.
    await t.binding.handlePopRoute();
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(title, findsNothing);
    expect(find.text('배경음'), findsOneWidget);
    await tap(t, '라이선스');
    await t.pump(const Duration(seconds: 1));
    expect(scale(find.byType(LicensePage)), 2);
    expect(t.takeException(), isNull);
  });

  test('스토어에 올릴 처리방침 페이지가 앱의 글과 같다(다르면 dart run tool/make_privacy.dart)', () {
    expect(privacySections, isNotEmpty);
    expect(File('../docs/privacy.html').readAsStringSync(), privacyHtml());
  });

  test('처리방침대로 앱은 인터넷 권한을 요구하지 않는다', () {
    expect(File('android/app/src/main/AndroidManifest.xml').readAsStringSync(), isNot(contains('android.permission')));
  });

  test('iOS 앱의 기본 언어가 한국어다', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    expect(project, contains('developmentRegion = ko;'));
    expect(File('ios/Runner/Info.plist').readAsStringSync(),
        matches(RegExp(r'<key>CFBundleLocalizations</key>\s*<array>\s*<string>ko</string>\s*</array>')));
  });

  test('웹 버전은 글꼴을 파일 안에 담아 바깥 서버에 요청하지 않는다', () {
    final html = File('../index.html').readAsStringSync();
    expect(html, isNot(contains('googleapis')));
    expect(html, isNot(contains('gstatic')));
    expect('@font-face'.allMatches(html), hasLength(2));
    expect(utf8.encode(html).length, lessThan(400 * 1000));
  });
}
