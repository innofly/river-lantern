// lib/privacy.dart의 글로 스토어에 올릴 웹 페이지를 만듭니다. app 폴더에서 실행: dart run tool/make_privacy.dart
import 'dart:io';

import 'package:river_lantern/privacy.dart';

void main() => File('../docs/privacy.html').writeAsStringSync(privacyHtml());
