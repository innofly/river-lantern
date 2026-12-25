// 앱을 켜면 나오는 시작 화면: 밤 강에 등불을 실은 종이배가 떠 있고, 화면을 누르면 메뉴로 넘어갑니다.
//
// 아이폰의 시스템 시작 화면(LaunchScreen.storyboard)과 웹의 첫 화면(web/index.html)은 이 화면이 움직이기 직전의
// 모습이라, 멈춰 있던 그림이 그대로 움직이기 시작하는 것처럼 보입니다.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'haptics.dart';

/// 시작 화면의 남색. tool/prepare_launch.py의 NAVY와 같은 값입니다.
const launchNavy = Color(0xFF02122A);

/// 그림의 기준 크기. 아래 좌표는 모두 이 크기를 기준으로 합니다.
const launchSize = Size(928, 1695);

enum _Move { still, moon, water, glint, boat, glow, lamp, fly }

/// 뒤에서 앞으로 그리는 순서. 자리와 불투명도는 art/river_lantern_launch/layers/layout.json의 값입니다.
const _layers = <(String, _Move, Rect, double)>[
  ('river_clean', _Move.still, Rect.fromLTWH(0, 0, 928, 1695), 1),
  ('moon_reflection', _Move.moon, Rect.fromLTWH(267, 66, 402, 324), .79),
  ('ripple', _Move.water, Rect.fromLTWH(167, 1055, 588, 72), .69),
  ('glint_01', _Move.glint, Rect.fromLTWH(288, 1101, 346, 36), .99),
  ('glint_02', _Move.glint, Rect.fromLTWH(329, 1139, 264, 31), .98),
  ('glint_03', _Move.glint, Rect.fromLTWH(372, 1172, 174, 23), .9),
  ('glint_04', _Move.glint, Rect.fromLTWH(408, 1201, 105, 18), .79),
  ('glint_05', _Move.glint, Rect.fromLTWH(431, 1226, 61, 15), .64),
  ('lantern_glow', _Move.glow, Rect.fromLTWH(185, 609, 552, 552), 1),
  ('boat_back', _Move.boat, Rect.fromLTWH(231, 943, 460, 172), 1),
  ('lantern', _Move.lamp, Rect.fromLTWH(302, 722, 320, 356), 1),
  ('boat_front', _Move.boat, Rect.fromLTWH(231, 943, 460, 172), 1),
  ('firefly_01', _Move.fly, Rect.fromLTWH(764, 717, 24, 24), .86),
  ('firefly_02', _Move.fly, Rect.fromLTWH(177, 825, 40, 40), .88),
  ('firefly_03', _Move.fly, Rect.fromLTWH(651, 910, 54, 54), 1),
  ('firefly_04', _Move.fly, Rect.fromLTWH(127, 1066, 36, 36), .95),
  ('firefly_05', _Move.fly, Rect.fromLTWH(707, 1150, 56, 56), 1),
];

/// 배가 기우는 축과, 배 안에서 등불이 기우는 축.
const _boatPivot = Offset(461, 1095), _lampPivot = Offset(461, 1006);

/// 배의 흔들림: 한 번 오르내리는 시간(초), 위아래 폭, 배의 기울기와 배 안에서 등불이 반대로 기우는 정도(도).
const launchBob = 12.0;
const _swaySec = 4.2, _boatTilt = 2.1, _lampTilt = 2.6;

/// 수면의 빛과 잔물결은 배를 조금만 따라갑니다.
const launchWaterFollow = 4 / 7;

/// 시작 화면 그림들.
class LaunchArt {
  const LaunchArt(this.images, this.title);

  /// _layers와 같은 순서.
  final List<ui.Image> images;
  final ui.Image title;

  static Future<LaunchArt> load({AssetBundle? bundle}) async {
    final b = bundle ?? rootBundle;
    Future<ui.Image> read(String name) async {
      final data = await b.load('assets/images/launch/$name.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    }

    final images = await Future.wait([for (final l in _layers) read(l.$1), read('title')]);
    return LaunchArt(images.sublist(0, _layers.length), images.last);
  }

  static int _index(String name) => _layers.indexWhere((l) => l.$1 == name);

  /// 층 하나의 그림.
  ui.Image layer(String name) => images[_index(name)];

  /// 층 하나를 시작 화면에서의 자리(launchSize 좌표)와 불투명도로 그립니다.
  void drawLayer(Canvas c, String name) {
    final i = _index(name);
    final (_, _, rect, alpha) = _layers[i];
    final img = images[i];
    c.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        rect,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(255, 255, 255, alpha));
  }

  void dispose() {
    for (final i in images) {
      i.dispose();
    }
    title.dispose();
  }
}

/// 강 풍경과 제목, 준비가 끝나면 나오는 안내 글. 화면을 가득 채우고, 가로로 넓은 창에서는 높이에 맞춥니다.
class LaunchScreen extends StatefulWidget {
  const LaunchScreen({super.key, this.art, this.ready = false, this.failed = false});

  /// 읽지 못했으면 남색 배경과 안내 글만 보입니다.
  final LaunchArt? art;

  /// 누르면 바로 넘어갈 수 있는지.
  final bool ready;

  /// 준비에 실패해, 누르면 다시 시도하는지.
  final bool failed;

  /// 화면 크기에 맞춘 그림의 배율(그림은 늘 화면 가운데에 놓입니다).
  static double scaleFor(Size s) {
    final byHeight = s.height / launchSize.height;
    return s.width > s.height * .95 ? byHeight : math.max(s.width / launchSize.width, byHeight);
  }

  @override
  State<LaunchScreen> createState() => _LaunchScreenState();
}

class _LaunchScreenState extends State<LaunchScreen> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier(0.0);
  late final Ticker _ticker = createTicker((d) => _time.value = d.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // '동작 줄이기'를 켠 사람에게는 움직이지 않는 그림을 보여 줍니다.
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.art;
    return ColoredBox(
      color: launchNavy,
      child: LayoutBuilder(builder: (_, box) {
        final size = box.biggest;
        final tw = size.height * .305;
        final th = a == null ? 0.0 : tw * a.title.height / a.title.width;
        return Stack(fit: StackFit.expand, children: [
          if (a != null) ...[
            RepaintBoundary(child: CustomPaint(painter: _RiverPainter(a.images, _time))),
            Positioned(
              left: (size.width - tw) / 2,
              top: size.height * .338 - th / 2,
              width: tw,
              height: th,
              child: RawImage(image: a.title, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
            ),
          ],
          // 금빛 반사 아래의 빈 물 위.
          Positioned(
            left: 16,
            right: 16,
            top: math.min(size.height * .9,
                size.height / 2 + (1322 - launchSize.height / 2) * LaunchScreen.scaleFor(size)),
            child: AnimatedOpacity(
              opacity: widget.ready || widget.failed ? 1 : 0,
              duration: const Duration(milliseconds: 500),
              child: _Prompt(widget.failed ? '준비하지 못했어요\n화면을 눌러 다시 시도하세요' : '화면을 눌러 시작하세요', _time, (size.height * .0246).clamp(18, 34).toDouble()),
            ),
          ),
        ]);
      }),
    );
  }
}

/// "화면을 눌러 시작하세요". 천천히 밝아졌다 어두워집니다.
class _Prompt extends StatelessWidget {
  const _Prompt(this.text, this.time, this.fontSize);
  final String text;
  final ValueNotifier<double> time;
  final double fontSize;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: time,
        builder: (_, t, child) => Opacity(opacity: .82 + .18 * math.cos(t * 2 * math.pi / 2.4), child: child),
        child: Text(
          text,
          textAlign: TextAlign.center,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontFamily: 'Jua',
            fontSize: fontSize,
            height: 1.2,
            color: const Color(0xFFFFEDC7),
            shadows: const [Shadow(color: Color(0xE6020F24), blurRadius: 8), Shadow(color: Color(0xE6020F24), blurRadius: 3)],
          ),
        ),
      );
}

class _RiverPainter extends CustomPainter {
  _RiverPainter(this.images, this.time) : super(repaint: time);
  final List<ui.Image> images;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas c, Size size) {
    final t = time.value;
    // 처음 1.6초 동안 움직임을 서서히 키웁니다. t=0의 모습이 시스템 시작 화면과 같아야 이어져 보입니다.
    final e = Curves.easeInOut.transform((t / 1.6).clamp(0, 1).toDouble());
    double wave(double sec, [double phase = 0]) => math.sin((t / sec + phase) * 2 * math.pi) * e;

    final bob = wave(_swaySec) * launchBob;
    final tilt = wave(_swaySec, .18) * _boatTilt * math.pi / 180;
    final lampTilt = -wave(_swaySec, .12) * _lampTilt * math.pi / 180;

    c.save();
    c.clipRect(Offset.zero & size);
    c.translate(size.width / 2, size.height / 2);
    c.scale(LaunchScreen.scaleFor(size));
    c.translate(-launchSize.width / 2, -launchSize.height / 2);
    final p = Paint()..filterQuality = FilterQuality.medium;
    for (var i = 0; i < _layers.length; i++) {
      final (_, move, rect, alpha) = _layers[i];
      final img = images[i];
      var a = alpha;
      c.save();
      switch (move) {
        case _Move.still:
          break;
        case _Move.moon:
          a *= 1 - .1 * e + .1 * wave(6.2, .3);
        case _Move.water:
          c.translate(0, bob * launchWaterFollow);
          a *= 1 - .12 * e + .12 * wave(_swaySec, .25);
          _stretch(c, rect.center, 1 + .03 * wave(_swaySec, .25));
        case _Move.glint:
          c.translate(0, bob * launchWaterFollow);
          a *= 1 - .16 * e + .16 * wave(2.3 + i * .23, i * .31);
          _stretch(c, rect.center, 1 + .035 * wave(2.7 + i * .19, i * .37));
        case _Move.boat || _Move.glow || _Move.lamp:
          c.translate(0, bob);
          _turn(c, _boatPivot, tilt);
          if (move == _Move.lamp) _turn(c, _lampPivot, lampTilt);
          if (move == _Move.glow) a *= 1 - .1 * e + .1 * wave(3.4, .1);
        case _Move.fly:
          a *= 1 - .4 * e + .4 * wave(3.3 + (i % 5) * .5, i * .23);
          c.translate(wave(7 + (i % 3) * 1.3, i * .4) * 9, wave(5.6 + (i % 4), i * .17) * 7);
      }
      p.color = Color.fromRGBO(255, 255, 255, a.clamp(0, 1).toDouble());
      c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), rect, p);
      c.restore();
    }
    c.restore();
  }

  static void _turn(Canvas c, Offset o, double angle) {
    c.translate(o.dx, o.dy);
    c.rotate(angle);
    c.translate(-o.dx, -o.dy);
  }

  static void _stretch(Canvas c, Offset o, double x) {
    c.translate(o.dx, 0);
    c.scale(x, 1);
    c.translate(-o.dx, 0);
  }

  @override
  bool shouldRepaint(_RiverPainter old) => old.images != images;
}

/// 게임을 준비하는 동안 시작 화면을 보여 주고, 화면을 누르면(엔터·스페이스도 가능) 게임으로 서서히 넘어갑니다.
class LaunchGate extends StatefulWidget {
  const LaunchGate({super.key, required this.load, this.art});

  /// 게임을 준비해 첫 화면을 돌려줍니다.
  final Future<Widget> Function() load;
  final LaunchArt? art;

  static const fade = Duration(milliseconds: 450);

  @override
  State<LaunchGate> createState() => _LaunchGateState();
}

class _LaunchGateState extends State<LaunchGate> {
  Widget? _app;

  /// 준비가 끝나기 전에 눌러도 기억해 두었다가, 끝나는 대로 넘어갑니다.
  bool _tapped = false, _gone = false;

  /// 준비에 실패했는지(저장 기록을 읽지 못함). 누르면 다시 시도합니다.
  bool _failed = false;

  bool get _leaving => _tapped && _app != null;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    try {
      final app = await widget.load();
      if (mounted) setState(() => _app = app);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _tapped = false;
      });
    }
  }

  void _tap() {
    if (_tapped) return;
    if (_failed) {
      setState(() => _failed = false);
      _prepare();
      return;
    }
    // 준비가 끝나기 전에는 진동 설정을 아직 읽지 못했으므로 울리지 않습니다.
    if (_app != null) Haptics.tick();
    setState(() => _tapped = true);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e.logicalKey != LogicalKeyboardKey.enter && e.logicalKey != LogicalKeyboardKey.space) return KeyEventResult.ignored;
    if (e is KeyDownEvent) _tap();
    return KeyEventResult.handled;
  }

  void _finish() {
    if (!_leaving || _gone) return;
    setState(() => _gone = true);
    // 이 프레임이 그려진 뒤에는 그림을 쓰는 곳이 없습니다.
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.art?.dispose());
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(fit: StackFit.expand, children: [
        // 게임은 누른 뒤에 만듭니다. 시작 화면 뒤에서 미리 돌며 배터리를 쓰지 않습니다.
        if (_leaving) KeyedSubtree(key: const ValueKey('app'), child: _app!),
        if (!_gone)
          IgnorePointer(
            key: const ValueKey('launch'),
            ignoring: _leaving,
            child: ExcludeFocus(
              excluding: _leaving,
              child: AnimatedOpacity(
                opacity: _leaving ? 0 : 1,
                duration: LaunchGate.fade,
                onEnd: _finish,
                child: Focus(
                  autofocus: true,
                  onKeyEvent: _onKey,
                  child: Semantics(
                    button: true,
                    label: _failed
                        ? '강물 등불. 준비하지 못했어요. 화면을 눌러 다시 시도하세요'
                        : _app == null
                        ? '강물 등불. 준비하고 있어요'
                        : '강물 등불. 화면을 눌러 시작하세요',
                    onTap: _tap,
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _tap,
                      child: LaunchScreen(art: widget.art, ready: _app != null && !_tapped, failed: _failed),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
