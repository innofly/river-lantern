// 앱을 켠 뒤 그림을 읽는 동안 보여 주는 강 풍경. 아이폰 시작 화면(LaunchScreen.storyboard)과 같은 배치라 이어져 보입니다.
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// 시작 화면의 남색. tool/prepare_launch.py의 NAVY와 같은 값입니다.
const launchNavy = Color(0xFF02122A);

/// 준비 화면 그림 두 장(강 풍경, 제목).
class LaunchArt {
  const LaunchArt(this.river, this.title);
  final ui.Image river, title;

  static Future<LaunchArt> load({AssetBundle? bundle}) async {
    final b = bundle ?? rootBundle;
    Future<ui.Image> read(String name) async {
      final data = await b.load('assets/images/launch/$name.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    }

    final (river, title) = await (read('river'), read('title')).wait;
    return LaunchArt(river, title);
  }

  void dispose() {
    river.dispose();
    title.dispose();
  }
}

/// 강 풍경과 제목. 화면을 가득 채우고, 가로로 넓은 창에서는 높이에 맞춥니다.
class LaunchScreen extends StatelessWidget {
  const LaunchScreen({super.key, this.art});

  /// 읽지 못했으면 남색 배경만 보입니다.
  final LaunchArt? art;

  @override
  Widget build(BuildContext context) {
    final a = art;
    return ColoredBox(
      color: launchNavy,
      child: a == null
          ? const SizedBox.expand()
          : LayoutBuilder(builder: (_, box) {
              final w = box.maxWidth, h = box.maxHeight;
              final tw = h * .305, th = tw * a.title.height / a.title.width;
              return Stack(fit: StackFit.expand, children: [
                RawImage(image: a.river, fit: w > h * .8 ? BoxFit.fitHeight : BoxFit.cover, filterQuality: FilterQuality.medium),
                Positioned(
                  left: (w - tw) / 2,
                  top: h * .338 - th / 2,
                  width: tw,
                  height: th,
                  child: Semantics(
                    label: '강물 등불',
                    image: true,
                    child: RawImage(image: a.title, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                  ),
                ),
              ]);
            }),
    );
  }
}

/// 준비가 끝날 때까지 강 풍경을 보여 주고, 끝나면 게임 위에서 서서히 걷어 냅니다.
class LaunchGate extends StatefulWidget {
  const LaunchGate({super.key, required this.load, this.art});

  /// 게임을 준비해 첫 화면을 돌려줍니다.
  final Future<Widget> Function() load;
  final LaunchArt? art;

  /// 준비가 아주 빨리 끝나도 풍경이 번쩍이고 사라지지 않도록 두는 최소 시간.
  static const atLeast = Duration(milliseconds: 900);
  static const fade = Duration(milliseconds: 450);

  @override
  State<LaunchGate> createState() => _LaunchGateState();
}

class _LaunchGateState extends State<LaunchGate> {
  Widget? _app;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    final (app, _) = await (widget.load(), Future<void>.delayed(LaunchGate.atLeast)).wait;
    if (mounted) setState(() => _app = app);
  }

  void _finish() {
    setState(() => _gone = true);
    // 이 프레임이 그려진 뒤에는 그림을 쓰는 곳이 없습니다.
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.art?.dispose());
  }

  @override
  Widget build(BuildContext context) {
    final app = _app;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(fit: StackFit.expand, children: [
        if (app != null) KeyedSubtree(key: const ValueKey('app'), child: app),
        if (!_gone)
          IgnorePointer(
            key: const ValueKey('launch'),
            child: AnimatedOpacity(
              opacity: app == null ? 1 : 0,
              duration: LaunchGate.fade,
              onEnd: _finish,
              child: LaunchScreen(art: widget.art),
            ),
          ),
      ]),
    );
  }
}
