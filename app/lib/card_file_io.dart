import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// 공유할 엽서 파일. 늘 같은 임시 파일에 덮어써서, 여러 번 보내도 폰에 쌓이지 않습니다.
Future<XFile> cardFile(Uint8List png) async {
  final dir = await Directory('${(await getTemporaryDirectory()).path}/lantern_card').create(recursive: true);
  final f = await File('${dir.path}/river-lantern.png').writeAsBytes(png, flush: true);
  return XFile(f.path, mimeType: 'image/png', name: 'river-lantern.png');
}
