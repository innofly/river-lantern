// 그림 파일을 게임 시작 전에 한 번에 읽어 메모리에 둡니다. 플레이 중에는 파일을 읽지 않습니다.
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'theme.dart';

class Art {
  Art._(this._images);

  final Map<String, ui.Image> _images;

  /// 모든 그림을 읽습니다. 동시에 풀어서(디코딩) 시작 시간을 줄입니다.
  static Future<Art> load({AssetBundle? bundle}) async {
    final b = bundle ?? rootBundle;
    final paths = allArtPaths();
    final images = await Future.wait(paths.map((p) async {
      final data = await b.load(p);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    }));
    return Art._({for (var i = 0; i < paths.length; i++) paths[i]: images[i]});
  }

  int get count => _images.length;

  /// 풀어 놓은 그림이 차지하는 메모리(바이트, RGBA 기준 근사값).
  int get bytes => _images.values.fold(0, (s, i) => s + i.width * i.height * 4);

  /// 테마 그림. [name]은 확장자 없는 파일 이름입니다.
  ui.Image of(RiverTheme t, String name) => _images['$artRoot/${t.folder}/$name.webp']!;

  /// 공통 그림. 예: 'fx/glow', 'ui/pause'.
  ui.Image common(String name) => _images['$artRoot/common/$name.webp']!;
}
