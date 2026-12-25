import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// 공유할 엽서 파일. 브라우저에서는 메모리에 있는 그림을 그대로 넘깁니다.
Future<XFile> cardFile(Uint8List png) async => XFile.fromData(png, mimeType: 'image/png', name: 'river-lantern.png');
