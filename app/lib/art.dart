// 그림 파일을 게임 시작 전에 한 번에 읽어 메모리에 둡니다. 플레이 중에는 파일을 읽지 않습니다.
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'theme.dart';

class Art {
  Art._(this._images, this._bundle);

  final Map<String, ui.Image> _images;
  final AssetBundle _bundle;
  final Map<int, Future<void>> _boatLoads = {};

  /// 모든 그림을 읽습니다. 동시에 풀어서(디코딩) 시작 시간을 줄입니다.
  /// 레벨별 배는 여기서 읽지 않습니다. [boats]로 쓰는 단계만 읽습니다.
  static Future<Art> load({AssetBundle? bundle}) async {
    final b = bundle ?? rootBundle;
    final paths = allArtPaths();
    final images = await Future.wait(paths.map((p) => _decode(b, p)));
    return Art._({for (var i = 0; i < paths.length; i++) paths[i]: images[i]}, b);
  }

  static Future<ui.Image> _decode(AssetBundle b, String path) async {
    final data = await b.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  /// 레벨별 배 한 단계(세 테마 × 발광·물결·배, 9장)를 읽어 둡니다. 이미 읽었거나 읽는 중이면 그 작업을 돌려줍니다.
  /// 실패하면 다음에 다시 시도할 수 있게 기록을 지웁니다. 그동안 배는 기본 그림으로 그려집니다.
  Future<void> boats(int tier) => _boatLoads[tier] ??= () async {
        try {
          final paths = [
            for (final t in themes)
              for (final l in boatLayers) boatPath(t, tier, l),
          ];
          final images = await Future.wait(paths.map((p) => _decode(_bundle, p)));
          for (var i = 0; i < paths.length; i++) {
            _images[paths[i]] = images[i];
          }
        } catch (_) {
          _boatLoads.remove(tier);
          rethrow;
        }
      }();

  /// 레벨별 배의 한 층. 아직 읽지 않았으면 null.
  ui.Image? boat(RiverTheme t, int tier, String layer) => _images[boatPath(t, tier, layer)];

  int get count => _images.length;

  /// 풀어 놓은 그림이 차지하는 메모리(바이트, RGBA 기준 근사값).
  int get bytes => _images.values.fold(0, (s, i) => s + i.width * i.height * 4);

  /// 테마 그림. [name]은 확장자 없는 파일 이름입니다.
  ui.Image of(RiverTheme t, String name) => _images['$artRoot/${t.folder}/$name.webp']!;

  /// 공통 그림. 예: 'fx/glow', 'ui/pause'.
  ui.Image common(String name) => _images['$artRoot/common/$name.webp']!;
}
