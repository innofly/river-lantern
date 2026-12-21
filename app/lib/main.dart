import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'game.dart';
import 'paint.dart';
import 'progress.dart';
import 'sound.dart';
import 'store.dart';
import 'theme.dart';

const deep = Color(0xFF06121B);
const ink = Color(0xFFF4EAD8);
const glow = Color(0xFFFFB84D);
const cream = Color(0xFFFFE2A8);
const soft = Color(0xFFCFDBE3);
const muted = Color(0xFF8FA6B5);

TextStyle jua(double size, [Color color = ink]) => TextStyle(fontFamily: 'Jua', fontSize: size, height: 1.05, color: color);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 세로 화면 고정. 가로로 돌리면 앞을 내다볼 거리가 너무 짧아집니다.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // 저장 기록과 그림을 함께 읽습니다. 그림을 못 읽으면 예전처럼 코드로 그린 화면으로 시작합니다.
  final (store, art) = await (Store.open(), Art.load().then<Art?>((a) => a, onError: (_) => null)).wait;
  // 지금 레벨의 배 그림도 먼저 읽어 둡니다. 실패해도 기본 배로 플레이할 수 있습니다.
  await art?.boats(tierForLevel(levelForXp(effectiveXp(store.xp)))).catchError((_) {});
  runApp(RiverApp(store: store, art: art));
}

class RiverApp extends StatelessWidget {
  const RiverApp({super.key, required this.store, this.art});
  final Store store;

  /// 미리 읽어 둔 그림. 없으면 코드로 그립니다.
  final Art? art;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '강물 등불',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'GowunDodum',
        scaffoldBackgroundColor: deep,
      ),
      // 시스템 글자 크기를 크게 해도 점수판이 넘치지 않도록 1.3배까지만 키웁니다.
      builder: (context, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
      home: GameScreen(store: store, art: art),
    );
  }
}

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.store, this.art});
  final Store store;
  final Art? art;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final Sfx sfx = Sfx(muted: widget.store.muted);
  late final RiverGame game = RiverGame(widget.store, sfx, art: widget.art);
  Art? get art => widget.art;
  late final AppLifecycleListener _life;
  final _mute = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _mute.value = sfx.muted;
    // 앱이 백그라운드로 가거나 전화가 오면 자동으로 멈춥니다.
    _life = AppLifecycleListener(onInactive: game.pause, onHide: game.pause);
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  void _start() {
    sfx.init();
    game.start();
  }

  void _toggleMute() {
    sfx.init();
    sfx.setMuted(!sfx.muted);
    widget.store.muted = sfx.muted;
    _mute.value = sfx.muted;
  }

  void _togglePause() => game.phase.value == Phase.play ? game.pause() : game.resume();

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    final left = k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyA;
    final right = k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.keyD;
    if (e is KeyDownEvent) {
      if (left) game.keyDir = -1;
      if (right) game.keyDir = 1;
      if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyP) _togglePause();
      if (k == LogicalKeyboardKey.keyM) _toggleMute();
    } else if (e is KeyUpEvent) {
      if ((left && game.keyDir < 0) || (right && game.keyDir > 0)) game.keyDir = 0;
    }
    return left || right ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  /// Android 뒤로 가기: 플레이 중이면 일시정지, 일시정지 중이면 메뉴로, 메뉴에서는 앱 종료.
  void _onBack(bool didPop, Object? _) {
    if (didPop) return;
    switch (game.phase.value) {
      case Phase.play:
        game.pause();
      case Phase.pause:
        game.toMenu();
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: game.phase,
      builder: (_, p, child) => PopScope(
        canPop: p == Phase.menu || p == Phase.over,
        onPopInvokedWithResult: _onBack,
        child: child!,
      ),
      // 어두운 배경이라 상태바 아이콘(시계, 배터리)을 밝게 표시합니다.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: _scaffold(),
      ),
    );
  }

  Widget _scaffold() {
    return Scaffold(
      body: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            _header(),
            Expanded(
              child: Stack(children: [
                Positioned.fill(
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) => game.aim(e.localPosition.dx),
                    onPointerMove: (e) => game.aim(e.localPosition.dx),
                    onPointerHover: (e) => game.aim(e.localPosition.dx),
                    child: ClipRect(child: GameWidget(game: game)),
                  ),
                ),
                Positioned(top: 10, left: 12, child: _lives()),
                Positioned.fill(child: _overlay()),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _header() {
    Widget stat(String label, ValueNotifier<int> v, Color color) => Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: TextStyle(fontSize: 13, color: art == null ? muted : const Color(0xFFB9C7D3), height: 1.1)),
            ValueListenableBuilder(
              valueListenable: v,
              builder: (_, n, _) => Text('$n', style: jua(22, color).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
            ),
          ],
        );

    final row = Row(children: [
        Expanded(flex: 5, child: Text('강물 등불', style: jua(24, cream), overflow: TextOverflow.ellipsis)),
        // 점수가 길어지면 좁은 화면에서는 숫자를 줄여 맞춥니다.
        Expanded(
          flex: 6,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              stat('점수', game.score, art == null ? glow : const Color(0xFFFFBD4B)),
              const SizedBox(width: 12),
              stat('최고', game.best, art == null ? ink : const Color(0xFFFFECC7)),
            ]),
          ),
        ),
        const SizedBox(width: 10),
        ValueListenableBuilder(
          valueListenable: _mute,
          builder: (_, m, _) => _IconBox(
            icon: m ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            image: art?.common(m ? 'ui/sound_off' : 'ui/sound_on'),
            look: game.look,
            art: art,
            label: m ? '소리 켜기' : '소리 끄기',
            onTap: _toggleMute,
          ),
        ),
        const SizedBox(width: 8),
        ValueListenableBuilder(
          valueListenable: game.phase,
          builder: (_, p, _) => _IconBox(
            icon: p == Phase.pause ? Icons.play_arrow_rounded : Icons.pause_rounded,
            image: art?.common(p == Phase.pause ? 'ui/resume' : 'ui/pause'),
            look: game.look,
            art: art,
            label: p == Phase.pause ? '계속하기' : '일시정지',
            onTap: p == Phase.play || p == Phase.pause ? _togglePause : null,
          ),
        ),
      ]);

    final a = art;
    if (a == null) {
      return Container(color: deep, padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), child: row);
    }
    // 테마 그림: 구간 수면 색 바탕 위에 반투명 점수판. 구간이 바뀌면 천천히 바뀝니다.
    return ValueListenableBuilder(
      valueListenable: game.look,
      builder: (_, look, child) => AnimatedContainer(
        duration: const Duration(milliseconds: 2500),
        color: hudBack[look],
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
        child: child,
      ),
      child: _ThemedPanel(
        art: a,
        look: game.look,
        name: 'hud',
        slice: const Rect.fromLTRB(60, 60, 1500, 132),
        child: Padding(padding: const EdgeInsets.fromLTRB(12, 4, 8, 4), child: row),
      ),
    );
  }

  Widget _lives() {
    return ListenableBuilder(
      listenable: Listenable.merge([game.phase, game.lives]),
      builder: (_, _) {
        final p = game.phase.value;
        if (p == Phase.menu || p == Phase.over) return const SizedBox.shrink();
        final a = art;
        if (a != null) {
          return Semantics(
            label: '남은 배 ${game.lives.value}척',
            child: _ThemedPanel(
              art: a,
              look: game.look,
              name: 'lives_panel',
              slice: const Rect.fromLTRB(56, 56, 348, 72),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < maxLives; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: RawImage(
                        image: a.common(i < game.lives.value ? 'ui/life_on' : 'ui/life_off'),
                        width: 24,
                        height: 18.5,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                ]),
              ),
            ),
          );
        }
        return Semantics(
          label: '남은 배 ${game.lives.value}척',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: const Color(0xB306121B), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              for (var i = 0; i < maxLives; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Opacity(
                    opacity: i < game.lives.value ? 1 : .18,
                    child: const CustomPaint(size: Size(26, 20), painter: _MiniBoat()),
                  ),
                ),
            ]),
          ),
        );
      },
    );
  }

  Widget _overlay() {
    return ValueListenableBuilder(
      valueListenable: game.phase,
      builder: (_, p, _) {
        final card = switch (p) {
          Phase.menu => _menuCard(),
          Phase.pause => _card([
              Text('잠시 멈춤', style: jua(44, cream), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              const Text('준비되면 다시 출발하세요.', style: TextStyle(fontSize: 16, color: soft), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              _GoButton('계속하기', game.resume),
            ]),
          Phase.over => _overCard(),
          _ => null,
        };
        if (card == null) return const SizedBox.shrink();
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x3306121B), Color(0xB306121B)],
            ),
          ),
          padding: const EdgeInsets.all(16),
          alignment: Alignment.center,
          child: SingleChildScrollView(child: card),
        );
      },
    );
  }

  Widget _card(List<Widget> children) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
      decoration: BoxDecoration(
        color: const Color(0xEB0B2233),
        border: Border.all(color: const Color(0x1FFFFFFF)),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 50, offset: Offset(0, 20))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }

  Widget _menuCard() {
    Widget rule(CustomPainter icon, String text) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: const Color(0x0DFFFFFF), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(6), child: CustomPaint(size: const Size(36, 36), painter: icon)),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 15, color: soft))),
          ]),
        );

    return _card([
      Text('강물 등불', style: jua(44, cream), textAlign: TextAlign.center),
      const SizedBox(height: 12),
      const Text('화면을 좌우로 끌어\n종이배를 움직이세요.',
          style: TextStyle(fontSize: 16, color: soft), textAlign: TextAlign.center),
      const SizedBox(height: 16),
      rule(const _RockIcon(), '바위·통나무 피하기 · 배 3척'),
      rule(const _LanternIcon(), '등불 연속 수집 ×2, ×3'),
      rule(const _GrazeIcon(), '아슬아슬 스치면 보너스'),
      const SizedBox(height: 4),
      _LevelPanel(game: game, art: art),
      const SizedBox(height: 12),
      const Text('난이도', style: TextStyle(fontSize: 14, color: muted)),
      const SizedBox(height: 6),
      _DiffPicker(game: game),
      const SizedBox(height: 16),
      _GoButton('시작하기', _start),
    ]);
  }

  Widget _overCard() {
    final title = switch (game.cause) {
      'log' => '통나무에 걸렸어요',
      'pillar' => '기둥에 부딪혔어요',
      'whirl' => '소용돌이에 빠졌어요',
      _ => '바위에 부딪혔어요',
    };
    Widget stat(String label, String value) => Expanded(
          child: Column(children: [
            Text(value, style: jua(22, ink)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 13, color: muted)),
          ]),
        );
    return _card([
      Text(title, style: jua(32, cream), textAlign: TextAlign.center),
      const SizedBox(height: 10),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('${game.score.value}',
            style: jua(56, glow).copyWith(height: 1, fontFeatures: const [FontFeature.tabularFigures()]),
            textAlign: TextAlign.center),
      ),
      const SizedBox(height: 8),
      Text(
        game.newBest ? '새 최고 기록이에요!' : '${game.diff.name} 최고 기록 ${game.best.value}',
        style: TextStyle(
            fontSize: 16, color: game.newBest ? cream : soft, fontWeight: game.newBest ? FontWeight.w700 : FontWeight.w400),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: const Color(0x0DFFFFFF), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          stat('등불', '${game.got}'),
          stat('최대 연속', '${game.maxChain}'),
          stat('아슬아슬', '${game.grazes}'),
        ]),
      ),
      const SizedBox(height: 8),
      Text('${game.section.name}까지 · ${game.dist.floor()}m',
          style: const TextStyle(fontSize: 14, color: muted), textAlign: TextAlign.center),
      if (game.reward case final r?) ...[
        const SizedBox(height: 12),
        _RewardPanel(key: ObjectKey(r), reward: r, art: art, look: game.look.value),
      ],
      const SizedBox(height: 16),
      _GoButton('다시 하기', _start, autofocus: true),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: game.toMenu,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          foregroundColor: ink,
          side: const BorderSide(color: Color(0x33FFFFFF)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: jua(18),
        ),
        child: const Text('난이도 바꾸기'),
      ),
    ]);
  }
}

class _GoButton extends StatelessWidget {
  const _GoButton(this.label, this.onTap, {this.autofocus = false});
  final String label;
  final VoidCallback onTap;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: Color(0xFFB9741F), offset: Offset(0, 4))],
      ),
      child: FilledButton(
        autofocus: autofocus,
        onPressed: onTap,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          backgroundColor: glow,
          foregroundColor: const Color(0xFF2A1503),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: jua(22),
        ),
        child: Text(label),
      ),
    );
  }
}

class _IconBox extends StatelessWidget {
  const _IconBox({required this.icon, required this.label, required this.onTap, this.image, this.art, this.look});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// 테마 그림이 있을 때 쓰는 아이콘 그림과 버튼 판.
  final ui.Image? image;
  final Art? art;
  final ValueNotifier<int>? look;

  @override
  Widget build(BuildContext context) {
    final a = art, img = image, lk = look;
    if (a != null && img != null && lk != null) {
      return Opacity(
        opacity: onTap == null ? .35 : 1,
        child: Semantics(
          button: true,
          label: label,
          child: SizedBox(
            width: 42,
            height: 42,
            child: _ThemedPanel(
              art: a,
              look: lk,
              name: 'button',
              slice: const Rect.fromLTRB(48, 48, 112, 112),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(11),
                  child: Center(child: RawImage(image: img, width: 24, height: 24, filterQuality: FilterQuality.medium)),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Opacity(
      opacity: onTap == null ? .35 : 1,
      child: Material(
        color: const Color(0xFF0F2A3D),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0x26FFFFFF)),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(width: 44, height: 44, child: Icon(icon, color: ink, size: 24, semanticLabel: label)),
        ),
      ),
    );
  }
}

class _DiffPicker extends StatelessWidget {
  const _DiffPicker({required this.game});
  final RiverGame game;

  @override
  Widget build(BuildContext context) {
    return StatefulBuilder(
      builder: (context, setState) => Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(color: const Color(0x0DFFFFFF), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          for (final d in diffs.values)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Semantics(
                  selected: game.diff.id == d.id,
                  button: true,
                  child: Material(
                    color: game.diff.id == d.id ? cream : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => game.setDiff(d.id)),
                      child: SizedBox(
                        height: 44,
                        child: Center(
                          child: Text(d.name,
                              style: jua(18, game.diff.id == d.id ? const Color(0xFF2A1503) : soft)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _MiniBoat extends CustomPainter {
  const _MiniBoat();

  @override
  void paint(Canvas c, Size s) {
    Path poly(List<double> xy) {
      final p = Path()..moveTo(xy[0], xy[1]);
      for (var i = 2; i < xy.length; i += 2) {
        p.lineTo(xy[i], xy[i + 1]);
      }
      return p..close();
    }

    c.drawPath(poly([13, 1, 5, 12, 13, 12]), Paint()..color = const Color(0xFFFBF6EA));
    c.drawPath(poly([13, 1, 21, 12, 13, 12]), Paint()..color = const Color(0xFFDDD0B6));
    c.drawPath(poly([1, 12, 25, 12, 20, 18, 6, 18]), Paint()..color = const Color(0xFFEFE5D2));
    c.drawPath(poly([13, 12, 25, 12, 20, 18, 13, 18]), Paint()..color = const Color(0xFFD4C6AB));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

final _iconRock = () {
  final r = math.Random(3);
  return randomRockShape((a, b) => a + r.nextDouble() * (b - a));
}();

class _RockIcon extends CustomPainter {
  const _RockIcon();

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF0F3147));
    drawRock(c, 18, 19, 11, _iconRock, 0, foam: false);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _GrazeIcon extends CustomPainter {
  const _GrazeIcon();

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF0F3147));
    drawRock(c, 11, 20, 8, _iconRock, 0, foam: false);
    c.save();
    c.translate(15, 13);
    c.scale(.7);
    const _MiniBoat().paint(c, const Size(26, 20));
    c.restore();
    final wind = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xAABFE6FF);
    c.drawArc(const Rect.fromLTWH(13, 22, 12, 8), .2, 2.2, false, wind);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _LanternIcon extends CustomPainter {
  const _LanternIcon();

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF0F3147));
    drawLantern(c, 18, 17, .95, 0);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// 테마별 점수판 바탕색(수면의 어두운 색).
const hudBack = [Color(0xFF041A2C), Color(0xFF032528), Color(0xFF0D0C2E)];

/// 테마 그림으로 만든 둥근 판. 판 그림은 실제 크기의 4배라 scale 4로 그리고, 가운데만 늘립니다.
/// 구간이 바뀌면 새 테마의 판으로 서서히 바뀝니다.
class _ThemedPanel extends StatelessWidget {
  const _ThemedPanel({required this.art, required this.look, required this.name, required this.slice, required this.child});
  final Art art;
  final ValueNotifier<int> look;
  final String name;
  final Rect slice;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(
        child: ValueListenableBuilder(
          valueListenable: look,
          builder: (_, i, _) => AnimatedSwitcher(
            duration: const Duration(milliseconds: 1200),
            // 기본 배치는 그림에 느슨한 크기를 줘 그림 원래 크기로 가운데에만 그려지므로, 칸을 꽉 채웁니다.
            layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, ?cur]),
            child: RawImage(
              key: ValueKey(i),
              image: art.of(themes[i], name),
              scale: 4,
              centerSlice: slice,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
      ),
      child,
    ]);
  }
}


// ---------------------------------------------------------------- 레벨과 배

/// 레벨별 종이배 그림(발광, 물결, 배를 겹친 것). [width]는 배 폭이고, 그림 전체는 그 2배 폭입니다.
/// 그림을 아직 읽지 않았거나 그림이 없으면 작은 기본 배를 그립니다.
class _BoatBadge extends StatelessWidget {
  const _BoatBadge({required this.art, required this.look, required this.tier, this.width = 40});
  final Art? art;
  final int look;
  final int tier;
  final double width;

  @override
  Widget build(BuildContext context) {
    final k = width / 56;
    final size = Size(112 * k, 96 * k);
    final a = art;
    Widget plain() => SizedBox.fromSize(
          size: size,
          child: const Center(child: CustomPaint(size: Size(26, 20), painter: _MiniBoat())),
        );
    if (a == null) return plain();
    return FutureBuilder(
      future: a.boats(tier),
      builder: (_, snap) {
        final t = themes[look];
        final layers = [for (final l in boatLayers) a.boat(t, tier, l)];
        if (layers.any((i) => i == null)) return plain();
        return CustomPaint(size: size, painter: _BoatBadgePainter(layers.cast<ui.Image>(), k));
      },
    );
  }
}

class _BoatBadgePainter extends CustomPainter {
  _BoatBadgePainter(this.layers, this.k);
  final List<ui.Image> layers;
  final double k;

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..filterQuality = FilterQuality.medium;
    // 기준점은 배 밑에서 12 위, 그림 한가운데. 자리는 scene.dart의 _boat와 같습니다.
    const ox = 56.0, oy = 56.0;
    Rect src(ui.Image i) => Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble());
    final [glow, wake, boat] = layers;
    final wh = 70 * wake.height / wake.width, bh = 56 * boat.height / boat.width;
    c.scale(k);
    c.drawImageRect(glow, src(glow), const Rect.fromLTWH(ox - 56, oy - 56, 112, 96), p);
    c.drawImageRect(wake, src(wake), Rect.fromLTWH(ox - 35, oy, 70, wh), p);
    c.drawImageRect(boat, src(boat), Rect.fromLTWH(ox - 28, oy + 12 - bh, 56, bh), p);
  }

  @override
  bool shouldRepaint(_BoatBadgePainter old) => old.layers != layers || old.k != k;
}

/// 경험치 막대.
class _XpBar extends StatelessWidget {
  const _XpBar(this.value);
  final double value;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 8,
        child: Stack(fit: StackFit.expand, children: [
          const ColoredBox(color: Color(0x1FFFFFFF)),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: value.clamp(0.0, 1.0),
            child: const DecoratedBox(
              decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFFFD27A), glow])),
            ),
          ),
        ]),
      ),
    );
  }
}

/// 메뉴의 레벨 칸: 지금 배, 레벨, 경험치 막대, 다음에 얻을 배.
class _LevelPanel extends StatelessWidget {
  const _LevelPanel({required this.game, required this.art});
  final RiverGame game;
  final Art? art;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: game.level,
      builder: (_, level, _) {
        final tier = boatTiers[game.boatTier];
        final next = nextTier(level);
        final progress = levelProgress(game.xp);
        final nextText = next == null ? '모든 배를 모았어요' : '다음 배 ${next.name} · Lv.${next.level}';
        return Semantics(
          label: '레벨 $level, ${tier.name}, 다음 레벨까지 ${(progress * 100).floor()}퍼센트. $nextText',
          excludeSemantics: true,
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
            decoration: BoxDecoration(color: const Color(0x0DFFFFFF), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              _BoatBadge(art: art, look: game.look.value, tier: game.boatTier, width: 44),
              const SizedBox(width: 4),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    Text('Lv.$level', style: jua(20, cream)),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(tier.name, style: const TextStyle(fontSize: 14, color: soft), overflow: TextOverflow.ellipsis),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  _XpBar(progress),
                  const SizedBox(height: 5),
                  Text(nextText, style: const TextStyle(fontSize: 12.5, color: muted)),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// 게임 오버 화면의 경험치 칸. 경험치 막대가 차오르고, 레벨이 오르거나 새 배를 얻으면 알려 줍니다.
class _RewardPanel extends StatelessWidget {
  const _RewardPanel({super.key, required this.reward, required this.art, required this.look});
  final RunReward reward;
  final Art? art;
  final int look;

  @override
  Widget build(BuildContext context) {
    final r = reward;
    final boat = r.newBoat;
    return Semantics(
      label: [
        '경험치 ${r.gain} 획득',
        if (r.leveledUp) '레벨 업, 레벨 ${r.levelAfter}' else '레벨 ${r.levelAfter}',
        if (boat != null) '새 배 ${boat.name}을 얻었어요',
      ].join('. '),
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: r.xpBefore.toDouble(), end: r.xpAfter.toDouble()),
        duration: Duration(milliseconds: r.gain == 0 ? 1 : 1400),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) {
          final xp = v.round();
          final level = levelForXp(xp);
          final up = level > r.levelBefore;
          final got = boat != null && level >= boat.level;
          return Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            decoration: BoxDecoration(
              color: up ? const Color(0x1AFFB84D) : const Color(0x0DFFFFFF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: up ? const Color(0x55FFB84D) : const Color(0x00000000)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text('경험치 +${r.gain}', style: jua(17, cream))),
                Text('Lv.$level', style: jua(17, up ? glow : ink)),
              ]),
              const SizedBox(height: 7),
              _XpBar(levelProgress(xp)),
              AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (up) ...[
                    const SizedBox(height: 10),
                    Text('레벨 업!  Lv.$level', style: jua(22, glow), textAlign: TextAlign.center),
                  ],
                  if (got) ...[
                    const SizedBox(height: 6),
                    Row(children: [
                      _BoatBadge(art: art, look: look, tier: boatTiers.indexOf(boat), width: 44),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('새 배를 얻었어요', style: TextStyle(fontSize: 13, color: soft)),
                          const SizedBox(height: 2),
                          Text(boat.name, style: jua(22, cream)),
                          const SizedBox(height: 2),
                          const Text('다음 판부터 이 배로 떠나요', style: TextStyle(fontSize: 12.5, color: muted)),
                        ]),
                      ),
                    ]),
                  ],
                ]),
              ),
            ]),
          );
        },
      ),
    );
  }
}
