import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'dock.dart';
import 'haptics.dart';
import 'game.dart';
import 'lantern_card.dart';
import 'launch.dart';
import 'letters.dart';
import 'level.dart' show sectionStarts, sections;
import 'paint.dart';
import 'privacy.dart';
import 'progress.dart';
import 'sound.dart';
import 'store.dart';
import 'theme.dart';
import 'tutorial.dart';

const deep = Color(0xFF06121B);
const ink = Color(0xFFF4EAD8);
const glow = Color(0xFFFFB84D);
const cream = Color(0xFFFFE2A8);
const soft = Color(0xFFCFDBE3);
const muted = Color(0xFF8FA6B5);

TextStyle jua(double size, [Color color = ink]) => TextStyle(fontFamily: 'Jua', fontFamilyFallback: const ['GowunDodum'], fontSize: size, height: 1.05, color: color);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  // 세로 화면 고정. 가로로 돌리면 앞을 내다볼 거리가 너무 짧아집니다.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // 시작 화면 그림을 먼저 읽어, 시스템 시작 화면이 사라지는 순간 바로 이어지게 합니다. 못 읽으면 남색만 보입니다.
  final launch = await LaunchArt.load().then<LaunchArt?>((a) => a, onError: (_) => null);
  runApp(LaunchGate(art: launch, load: prepareApp));
}

/// 화면에 보여 주는 버전. pubspec.yaml과 같아야 합니다(테스트로 확인).
const appVersion = '1.0.0';

/// 라이선스 화면에 글꼴을 더합니다. 쓰는 패키지들은 Flutter가 알아서 넣습니다.
void registerFontLicenses() => LicenseRegistry.addLicense(() async* {
      for (final (name, file) in const [('Jua', 'Jua'), ('Gowun Dodum', 'GowunDodum')]) {
        yield LicenseEntryWithLineBreaks(['글꼴 $name'], await rootBundle.loadString('assets/fonts/OFL-$file.txt'));
      }
    });

/// 저장 기록과 그림을 읽어 게임 화면을 만듭니다.
Future<Widget> prepareApp() async {
  // 그림을 못 읽으면 예전처럼 코드로 그린 화면으로 시작합니다.
  final (store, art) = await (Store.open(), Art.load().then<Art?>((a) => a, onError: (_) => null)).wait;
  Haptics.on = store.haptics;
  // 지금 레벨의 배 그림도 먼저 읽어 둡니다. 실패해도 기본 배로 플레이할 수 있습니다.
  await art?.boats(tierForLevel(levelForXp(effectiveXp(store.xp)))).catchError((_) {});
  return RiverApp(store: store, art: art, firstLesson: store.needsTutorial);
}

class RiverApp extends StatelessWidget {
  const RiverApp({super.key, required this.store, this.art, this.firstLesson = false, this.sfx});
  final Store store;
  final Sfx? sfx;

  /// 처음 켠 사람이면 메뉴 대신 튜토리얼부터 시작합니다.
  final bool firstLesson;

  /// 미리 읽어 둔 그림. 없으면 코드로 그립니다.
  final Art? art;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '강물 등불',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ko'),
      supportedLocales: const [Locale('ko')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'GowunDodum',
        scaffoldBackgroundColor: deep,
      ),
      // 시스템 글자 크기를 크게 해도 점수판이 넘치지 않도록 1.3배까지만 키웁니다.
      builder: (context, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
      home: GameScreen(store: store, art: art, firstLesson: firstLesson, sfx: sfx),
    );
  }
}

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.store, this.art, this.firstLesson = false, this.sfx});
  final Store store;
  final bool firstLesson;
  final Art? art;

  /// 테스트에서 가짜 소리로 바꿔 끼웁니다. 없으면 저장된 설정으로 만듭니다.
  final Sfx? sfx;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final Sfx sfx = widget.sfx ?? Sfx(music: widget.store.music, effects: widget.store.effects, before: widget.store.soundBefore);
  late final RiverGame game = RiverGame(widget.store, sfx, art: widget.art, firstLesson: widget.firstLesson);
  Art? get art => widget.art;
  late final AppLifecycleListener _life;
  final _mute = ValueNotifier(false);

  /// 펼쳐 놓은 편지(몇 번째 편지인지와 답장인지). null이면 닫힘.
  final _paper = ValueNotifier<_Paper?>(null);

  /// 메뉴에 보여 줄 편지: 기다리는 답장, 채우는 중인 편지, 모두 끝났으면 마지막으로 받은 편지.
  int get _shownLetter {
    final r = game.pendingReply ?? game.activeLetter;
    if (r != null) return r;
    var i = 0;
    while (i + 1 < letters.length && game.isOpen(i + 1)) {
      i++;
    }
    return i;
  }

  /// 메뉴의 편지 칩. 읽지 않은 후일담이 있으면 그것부터 펼칩니다.
  void _openPaper() => game.newsPending ? _openNews() : _openLetter();

  void _openNews() => _paper.value = (letter: 0, reply: false, card: false, news: true);

  void _openLetter() => _paper.value = (letter: _shownLetter, reply: game.pendingReply != null, card: false, news: false);

  @override
  void initState() {
    super.initState();
    _mute.value = sfx.muted;
    // 시작 화면을 눌러 들어온 뒤라 웹에서도 바로 소리를 낼 수 있습니다.
    sfx.init();
    // 앱이 백그라운드로 가거나 전화가 오면 자동으로 멈춥니다.
    _life = AppLifecycleListener(
      onInactive: game.pause,
      onHide: () {
        game.pause();
        sfx.setHidden(true);
      },
      onShow: () => sfx.setHidden(false),
      onResume: sfx.wake,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    game.reduceMotion = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _life.dispose();
    sfx.dispose();
    super.dispose();
  }

  /// 출발. 편지를 완성한 뒤 첫 출발이면 먼저 답장을 펼칩니다.
  void _start() {
    sfx.init();
    if (game.pendingReply case final i?) {
      _paper.value = (letter: i, reply: true, card: false, news: false);
      return;
    }
    if (game.newsPending) return _openNews();
    _paper.value = null;
    game.start();
  }

  void _closePaper() {
    if (_paper.value?.reply ?? false) game.readReply();
    if (_paper.value?.news ?? false) game.readNews();
    _paper.value = null;
  }

  /// 답장을 읽고 출발합니다.
  /// 마지막 편지의 답장 뒤에는 출발하기 전에 세 편을 잇는 엽서를 펼칩니다.
  void _departAfterReply() {
    final last = _paper.value?.letter == letters.length - 1;
    game.readReply();
    if (last) return _openCard();
    _start();
  }

  /// 후일담을 읽고 출발합니다.
  void _departAfterNews() {
    game.readNews();
    _start();
  }

  void _openCard() => _paper.value = (letter: letters.length - 1, reply: false, card: true, news: false);

  /// 편지의 구간부터 짧게 연습합니다.
  void _startPractice() {
    sfx.init();
    _paper.value = null;
    game.startPractice();
  }

  /// 문구를 골라 그림 엽서로 보내는 화면.
  Future<void> _openLanternCard() async {
    // 엽서가 화면을 다 덮으므로, 보는 동안 뒤의 강은 쉽니다.
    game.pauseEngine();
    await Navigator.of(context).push(PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => const LanternCardPage(),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ));
    if (mounted) game.resumeEngine();
  }

  void _startLesson() {
    sfx.init();
    _paper.value = null;
    game.startLesson();
  }

  /// 튜토리얼을 마친 뒤 와 있는 편지를 펼칩니다. 접으면 메뉴로 갑니다.
  void _readAfterLesson() {
    game.toMenu();
    _openPaper();
  }

  void _toggleMute() {
    sfx.init();
    sfx.setMuted(!sfx.muted);
    _saveSound();
  }

  void _saveSound() {
    widget.store
      ..music = sfx.music
      ..effects = sfx.effects
      ..soundBefore = sfx.before;
    _mute.value = sfx.muted;
  }

  /// 배경음, 효과음, 진동 스위치. 메뉴의 '설정'과 일시정지 화면에 같은 것을 씁니다.
  Widget _soundPanel() => _SoundPanel(
        listen: _mute,
        rows: [
          (
            '배경음',
            '강물 소리와 음악',
            () => sfx.music,
            (v) {
              sfx.setMusic(v);
              _saveSound();
            }
          ),
          (
            '효과음',
            '등불, 편지, 뱃고동',
            () => sfx.effects,
            (v) {
              sfx.setEffects(v);
              _saveSound();
              sfx.play('coin4.wav');
            }
          ),
          (
            '진동',
            '등불을 모으거나 부딪힐 때',
            () => Haptics.on,
            (v) {
              Haptics.on = v;
              widget.store.haptics = v;
              Haptics.light();
            }
          ),
        ],
      );

  /// 메뉴 위에 카드 한 장을 띄웁니다.
  void _showCard(List<Widget> children) => showDialog<void>(
        context: context,
        barrierLabel: '닫기',
        barrierColor: const Color(0xB306121B),
        builder: (context) => Dialog(
          backgroundColor: const Color(0x00000000),
          elevation: 0,
          insetPadding: const EdgeInsets.all(16),
          child: _card(children, footer: [
            const SizedBox(height: 6),
            _LineButton('닫기', () => Navigator.of(context).pop()),
          ]),
        ),
      );

  void _openSettings() => _showCard([
        Text('설정', style: jua(28, cream), textAlign: TextAlign.center),
        const SizedBox(height: 14),
        _soundPanel(),
        Wrap(alignment: WrapAlignment.center, children: [
          _TextLink(privacyTitle, _openPrivacy),
          _TextLink('라이선스', _openLicenses),
        ]),
        const Text('버전 $appVersion', style: TextStyle(fontSize: 13, color: muted), textAlign: TextAlign.center),
        const SizedBox(height: 6),
      ]);

  void _openPrivacy() {
    Widget body(String text) =>
        Text(keepAll(text), semanticsLabel: text, style: const TextStyle(fontSize: 15, height: 1.6, color: soft));
    _showCard([
      _LargeText(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(privacyTitle, style: jua(26, cream), textAlign: TextAlign.center),
        const SizedBox(height: 4),
        const Text(privacyDate, style: TextStyle(fontSize: 13, color: muted), textAlign: TextAlign.center),
        const SizedBox(height: 14),
        body(privacyIntro),
        for (final (title, text) in privacySections) ...[
          const SizedBox(height: 18),
          Semantics(header: true, child: Text(title, style: jua(18, cream))),
          const SizedBox(height: 4),
          body(text),
        ],
      ])),
      const SizedBox(height: 8),
    ]);
  }

  void _openLicenses() => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (context) => Theme(
          data: ThemeData(
            fontFamily: 'GowunDodum',
            colorScheme: ColorScheme.fromSeed(seedColor: deep, brightness: Brightness.dark, surface: deep, primary: glow),
            cardColor: deep,
          ),
          child: const _LargeText(LicensePage(applicationName: '강물 등불', applicationVersion: '버전 $appVersion')),
        ),
      ));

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

  /// Android 뒤로 가기: 플레이 중이면 일시정지, 일시정지 중이거나 판이 끝났으면 메뉴로, 메뉴에서는 앱 종료.
  void _onBack(bool didPop, Object? _) {
    if (didPop) return;
    if (_paper.value != null) return _closePaper();
    switch (game.phase.value) {
      case Phase.play:
        game.pause();
      case Phase.pause || Phase.over:
        game.toMenu();
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([game.phase, _paper]),
      builder: (_, child) => PopScope(
        canPop: _paper.value == null && game.phase.value == Phase.menu,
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
                    onPointerDown: (e) => game.aim(e.localPosition.dx, down: true),
                    onPointerMove: (e) => game.aim(e.localPosition.dx),
                    onPointerHover: (e) => game.aim(e.localPosition.dx),
                    child: ClipRect(child: GameWidget(game: game)),
                  ),
                ),
                Positioned(
                  top: 10,
                  left: 12,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [_lives(), _starHud()]),
                    _practiceTag(),
                  ]),
                ),
                Positioned.fill(child: _lessonLayer()),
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
        SizedBox(width: art == null ? 10 : 7),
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
        SizedBox(width: art == null ? 8 : 2),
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
      return Container(color: deep, padding: const EdgeInsets.fromLTRB(16, 6, 16, 6), child: row);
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
        child: Padding(padding: const EdgeInsets.fromLTRB(12, 1, 5, 1), child: row),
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

  /// 연습 중이라는 표시. 이 판이 기록에 들어가지 않는다는 것을 알려 줍니다.
  Widget _practiceTag() {
    return ValueListenableBuilder(
      valueListenable: game.phase,
      builder: (_, p, _) {
        if (game.practice == null || p == Phase.menu || p == Phase.over) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: const Color(0xB306121B), borderRadius: BorderRadius.circular(12)),
          child: const Text('편지 연습 · 기록 제외', style: TextStyle(fontSize: 13, color: soft)),
        );
      },
    );
  }

  /// 편지 진행 표시: 남은 배 옆에 둡니다. 첫 편지는 별(등불 하나에 꼭짓점 하나), 두 번째 편지는 방울 세 개,
  /// 세 번째 편지는 달과 토끼 등입니다. 세 번째 편지를 끝낸 뒤 반대쪽 그림을 모으는 판에서도 보입니다.
  /// 편지를 채우는 중에 시작한 판에서만 보이고, 완성한 판에서는 끝까지 다 켜진 채로 남습니다.
  Widget _starHud() {
    return ListenableBuilder(
      listenable: Listenable.merge([game.phase, game.stars, game.bells, game.lamps]),
      builder: (_, _) {
        final p = game.phase.value;
        final i = game.runLetter ?? (game.runLamps ? 2 : null);
        if (p == Phase.menu || p == Phase.over || i == null) return const SizedBox.shrink();
        final l = letters[i];
        final n = game.runLamps ? lampCount(game.lamps.value) : game.progressOf(i).value;
        final goal = game.runLamps ? 2 : l.goal;
        return Semantics(
          label: game.runLamps ? '다리 그림 2개 중 $n개' : '편지 ${l.unit} ${l.goal}개 중 $n개',
          excludeSemantics: true,
          child: Container(
            margin: const EdgeInsets.only(left: 8),
            padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
            decoration: BoxDecoration(color: const Color(0xB306121B), borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: n.toDouble()),
                duration: const Duration(milliseconds: 350),
                builder: (_, v, _) => CustomPaint(
                    size: Size(progressWidth(i, 28), 28), painter: letterProgress(i, v, lamps: game.lamps.value)),
              ),
              const SizedBox(width: 4),
              Text('$n/$goal', style: jua(16, n >= goal ? glow : cream)),
            ]),
          ),
        );
      },
    );
  }

  /// 튜토리얼 안내 글과 건너뛰기 버튼. 안내 글은 끌기를 막지 않습니다.
  Widget _lessonLayer() {
    return ValueListenableBuilder(
      valueListenable: game.phase,
      builder: (_, p, _) {
        final lesson = game.lesson;
        if (lesson == null || p != Phase.play) return const SizedBox.shrink();
        return Stack(children: [
          Positioned(
            top: 6,
            right: 12,
            child: TextButton(
              onPressed: game.skipLesson,
              style: TextButton.styleFrom(
                foregroundColor: ink,
                backgroundColor: const Color(0xB306121B),
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('건너뛰기', style: TextStyle(fontSize: 15)),
            ),
          ),
          Positioned(
            top: 64,
            left: 16,
            right: 16,
            child: IgnorePointer(
              child: Center(
                child: ValueListenableBuilder(
                  valueListenable: lesson.view,
                  builder: (_, v, _) => AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: _LessonNote(key: ValueKey(v.step), step: v.step, n: v.n),
                  ),
                ),
              ),
            ),
          ),
        ]);
      },
    );
  }

  /// 튜토리얼을 마친 화면. 첫 편지로 이어집니다.
  Widget _lessonDoneCard() {
    final letter = game.isOpen(0) && !game.isDone(0);
    return _card([
      Text('떠날 준비가 됐어요', style: jua(32, cream), textAlign: TextAlign.center),
      const SizedBox(height: 16),
      _rule(const _RockIcon(), '배 3척을 모두 잃으면 끝나요'),
      _rule(const _LanternIcon(), '등불을 이어 모으면 점수 ×2, ×3'),
      _rule(const _GrazeIcon(), '바위를 살짝 스치면 보너스'),
      _rule(const _WhirlIcon(), '소용돌이에 돌면 연속이 끊겨요'),
      const SizedBox(height: 8),
      if (letter) ...[
        const Text('강가에서 편지 한 통이 왔어요.', style: TextStyle(fontSize: 16, color: soft), textAlign: TextAlign.center),
        const SizedBox(height: 14),
        _GoButton('편지 읽기', _readAfterLesson, autofocus: true),
      ] else
        _GoButton('출발하기', _start, autofocus: true),
      const SizedBox(height: 12),
      _LineButton('메뉴로', game.toMenu),
    ]);
  }

  Widget _overlay() {
    return ListenableBuilder(
      listenable: Listenable.merge([game.phase, _paper]),
      builder: (_, _) {
        if (game.lessonWaiting) return const SizedBox.shrink();
        final p = game.phase.value;
        final paper = _paper.value;
        final card = paper != null
            ? (paper.news ? _newsPaper() : paper.card ? _postcard() : _paperCard(paper))
            : switch (p) {
          Phase.menu => LayoutBuilder(builder: (_, box) => _menuCard(box.maxHeight)),
          Phase.pause => _card([
              Text('잠시 멈춤', style: jua(44, cream), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              const Text('준비되면 다시 출발하세요.', style: TextStyle(fontSize: 16, color: soft), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              _soundPanel(),
            ], footer: [
              const SizedBox(height: 8),
              _GoButton('계속하기', game.resume),
              const SizedBox(height: 12),
              _LineButton('메뉴로', game.toMenu),
              if (game.lesson == null && game.practice == null) ...[
                const SizedBox(height: 8),
                const Text('메뉴로 가면 이번 판은 기록되지 않아요.',
                    style: TextStyle(fontSize: 13, color: muted), textAlign: TextAlign.center),
              ],
            ]),
          Phase.over => game.lesson != null ? _lessonDoneCard() : _overCard(),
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
          // 강은 화면 끝까지 흐르고, 카드는 안드로이드 버튼 줄이나 아이폰 홈 막대에 가리지 않습니다.
          padding: EdgeInsets.fromLTRB(16, 16, 16, math.max(16, MediaQuery.viewPaddingOf(context).bottom + 8)),
          alignment: Alignment.center,
          child: paper != null ? SingleChildScrollView(child: card) : card,
        );
      },
    );
  }

  /// 가운데 카드. 화면이 낮으면 [children]만 위아래로 움직이고, 버튼([footer])은 늘 아래에 보입니다.
  Widget _card(List<Widget> children, {List<Widget> footer = const []}) {
    Widget column(List<Widget> c) =>
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: c);
    return LayoutBuilder(builder: (_, box) {
      // 분할 화면처럼 아주 낮으면 버튼까지 함께 움직입니다.
      final tiny = box.maxHeight < 360;
      return Container(
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
        decoration: BoxDecoration(
          color: const Color(0xEB0B2233),
          border: Border.all(color: const Color(0x1FFFFFFF)),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 50, offset: Offset(0, 20))],
        ),
        child: column([
          Flexible(child: SingleChildScrollView(child: column([...children, if (tiny) ...footer]))),
          if (!tiny) ...footer,
        ]),
      );
    });
  }

  /// 메뉴 카드가 설명 세 줄까지 모두 보이는 높이.
  static const _menuHeight = 674.0;

  /// 그림과 한 줄 설명.
  Widget _rule(CustomPainter icon, String text) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: const Color(0x0DFFFFFF), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(6), child: CustomPaint(size: const Size(36, 36), painter: icon)),
            const SizedBox(width: 12),
            Expanded(child: Text(keepAll(text), semanticsLabel: text, style: const TextStyle(fontSize: 15, color: soft))),
          ]),
        );

  Widget _menuCard(double height) {
    // 세 줄 설명은 튜토리얼에도 있으므로, 난이도까지 한눈에 들어오지 않는 낮은 화면에서는 뺍니다.
    final rules = height >= (game.decoChoices.isEmpty ? _menuHeight : _menuHeight + 84);
    return _card([
      // 아주 낮은 화면에서는 맨 위 줄에도 있는 제목을 뺍니다.
      if (height >= _menuHeight - 170) ...[
        Text('강물 등불', style: jua(44, cream), textAlign: TextAlign.center),
        const SizedBox(height: 8),
      ],
      const Text('화면을 좌우로 끌어\n종이배를 움직이세요.',
          style: TextStyle(fontSize: 16, color: soft), textAlign: TextAlign.center),
      const SizedBox(height: 12),
      _LetterChip(game: game, letter: _shownLetter, onOpen: _openPaper),
      const SizedBox(height: 8),
      if (rules) ...[
        _rule(const _RockIcon(), '바위·통나무 피하기 · 배 3척'),
        _rule(const _LanternIcon(), '등불 연속 수집 ×2, ×3'),
        _rule(const _GrazeIcon(), '아슬아슬 스치면 보너스'),
      ],
      _LevelPanel(game: game, art: art),
      if (game.decoChoices.isNotEmpty) _DecoPicker(game: game),
      const SizedBox(height: 10),
      const Text('난이도', style: TextStyle(fontSize: 14, color: muted)),
      const SizedBox(height: 6),
      _DiffPicker(game: game),
    ], footer: [
      const SizedBox(height: 12),
      _GoButton('시작하기', _start),
      const SizedBox(height: 4),
      Wrap(alignment: WrapAlignment.spaceEvenly, children: [
        for (final (label, onTap) in [
          ('조작 배우기', _startLesson),
          ('등불 엽서', _openLanternCard),
          ('설정', _openSettings),
        ])
          _TextLink(label, onTap),
      ]),
    ]);
  }

  /// 편지 연습이 끝난 화면. 점수와 경험치 대신 편지 소식만 보여 줍니다.
  Widget _practiceOverCard(int i) {
    final done = game.practiceDone;
    final crashed = game.lives.value <= 0;
    return _card([
      Text(done ? '해냈어요' : (crashed ? _causeText : '연습을 마쳤어요'),
          style: jua(32, cream), textAlign: TextAlign.center),
      const SizedBox(height: 10),
      Text('${sections[i].name} 편지 연습', style: const TextStyle(fontSize: 16, color: soft), textAlign: TextAlign.center),
      const SizedBox(height: 14),
      _LetterResult(game: game, letter: i),
      const SizedBox(height: 10),
      const Text('연습은 최고 기록과 경험치에 들어가지 않아요.',
          style: TextStyle(fontSize: 13, color: muted), textAlign: TextAlign.center),
      const SizedBox(height: 16),
      if (game.pendingReply != null)
        _GoButton('답장 읽기', _start, autofocus: true)
      else if (game.practiceLetter != null)
        _GoButton('한 번 더 연습', _startPractice, autofocus: true)
      else
        _GoButton('출발하기', _start, autofocus: true),
      const SizedBox(height: 12),
      _LineButton('메뉴로', game.toMenu),
    ]);
  }

  String get _causeText => switch (game.cause) {
        'log' => '통나무에 걸렸어요',
        'pillar' => '기둥에 부딪혔어요',
        _ => '바위에 부딪혔어요',
      };

  Widget _overCard() {
    if (game.practice case final i?) return _practiceOverCard(i);
    Widget stat(String label, String value) => Expanded(
          child: Column(children: [
            Text(value, style: jua(22, ink)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 13, color: muted)),
          ]),
        );
    return _card([
      Text(_causeText, style: jua(32, cream), textAlign: TextAlign.center),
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
      const SizedBox(height: 2),
      Text('지금까지 모은 등불 ${withCommas(game.lanterns)}개',
          style: const TextStyle(fontSize: 14, color: muted), textAlign: TextAlign.center),
      if (game.lanterns < dockLightsAt) ...[
        const SizedBox(height: 2),
        const Text('$dockLightsAt개가 되면 나루에 등불길이 생겨요',
            style: TextStyle(fontSize: 14, color: soft), textAlign: TextAlign.center),
      ],
      if (game.dockJustGrown) ...[
        const SizedBox(height: 12),
        const _NewsRow(icon: _LanternIcon(), title: '나루에 등불길이 생겼어요', sub: '다음 출발 때 불이 켜져요'),
      ],
      if (game.newsPending) ...[
        const SizedBox(height: 12),
        const _NewsRow(icon: _NightBoatIcon(), title: '안부 편지가 왔어요', sub: '다음 출발 때 펼쳐져요'),
      ],
      if (game.runLetter ?? (game.runLamps ? 2 : null) case final i?) ...[
        const SizedBox(height: 12),
        _LetterResult(game: game, letter: i),
      ],
      if (game.reward case final r?) ...[
        const SizedBox(height: 12),
        _RewardPanel(key: ObjectKey(r), reward: r, art: art, look: game.look.value),
      ],
    ], footer: [
      const SizedBox(height: 16),
      _GoButton('다시 하기', _start, autofocus: true),
      const SizedBox(height: 12),
      if (game.practiceLetter case final i?) ...[
        _LineButton(practiceLabel(i), _startPractice),
        const SizedBox(height: 8),
      ],
      _LineButton('난이도 바꾸기', game.toMenu),
    ]);
  }
}

/// 이름 뒤에 받침에 맞는 '을/를'을 붙입니다.
String withObject(String name) {
  final c = name.codeUnitAt(name.length - 1);
  return (c - 0xAC00) % 28 == 0 ? '$name를' : '$name을';
}

/// 12345 → '12,345'
String withCommas(int n) => '$n'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');

/// 튜토리얼 안내: 지금 할 일과 진행 점.
class _LessonNote extends StatelessWidget {
  const _LessonNote({super.key, required this.step, required this.n});
  final LessonStep step;
  final int n;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        label: '${step.title}. ${step.note} ${step.goal}번 중 $n번',
        excludeSemantics: true,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 320),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          decoration: BoxDecoration(
            color: const Color(0xD90B2233),
            border: Border.all(color: const Color(0x1FFFFFFF)),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(step.title, style: jua(24, cream), textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(step.note, style: const TextStyle(fontSize: 15, color: soft), textAlign: TextAlign.center),
            const SizedBox(height: 10),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < step.goal; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: i < n ? glow : const Color(0x33FFFFFF)),
                ),
            ]),
          ]),
        ),
      );
}

/// 길게 읽는 글은 폰의 글자 크기 설정을 두 배까지 따릅니다. 게임 화면은 1.3배까지만 키웁니다(RiverApp).
class _LargeText extends StatelessWidget {
  const _LargeText(this.child);
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: MediaQueryData.fromView(View.of(context)).textScaler.clamp(maxScaleFactor: 2)),
        child: child,
      );
}

/// 편지 연습 버튼 글. 예: '편지 연습 · 연꽃 못부터'
String practiceLabel(int letter) => '편지 연습 · ${sections[letter].name}부터';

/// 테두리 없는 작은 글자 버튼.
class _TextLink extends StatelessWidget {
  const _TextLink(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
            foregroundColor: soft, minimumSize: const Size(72, 44), padding: const EdgeInsets.symmetric(horizontal: 8)),
        child: Text(label, style: const TextStyle(fontSize: 15)),
      );
}

/// 테두리만 있는 보조 버튼.
class _LineButton extends StatelessWidget {
  const _LineButton(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          foregroundColor: ink,
          backgroundColor: const Color(0x8006121B),
          side: const BorderSide(color: Color(0x33FFFFFF)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: jua(18),
        ),
        child: Text(label),
      );
}

/// 켜고 끄는 스위치 줄 모음. 각 줄은 (이름, 설명, 지금 값, 바꾸기)입니다.
class _SoundPanel extends StatefulWidget {
  const _SoundPanel({required this.rows, required this.listen});
  final List<(String, String, bool Function(), void Function(bool))> rows;

  /// 화면 위 스피커 버튼으로 바뀌었을 때도 다시 그립니다.
  final Listenable listen;

  @override
  State<_SoundPanel> createState() => _SoundPanelState();
}

class _SoundPanelState extends State<_SoundPanel> {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.listen,
        builder: (_, _) => Column(children: [
          for (final (name, note, get, set) in widget.rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                toggled: get(),
                label: '$name. $note',
                excludeSemantics: true,
                onTap: () => setState(() => set(!get())),
                child: Material(
                  color: const Color(0x0DFFFFFF),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => setState(() => set(!get())),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(name, style: jua(18, ink)),
                            const SizedBox(height: 2),
                            Text(note, style: const TextStyle(fontSize: 13, color: muted)),
                          ]),
                        ),
                        Switch(
                          value: get(),
                          onChanged: (v) => setState(() => set(v)),
                          activeThumbColor: const Color(0xFF2A1503),
                          activeTrackColor: glow,
                          inactiveThumbColor: muted,
                          inactiveTrackColor: const Color(0xFF0F2A3D),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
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
          // 보이는 판은 42px, 누를 수 있는 자리는 48px입니다.
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(fit: StackFit.expand, children: [
              Padding(
                padding: const EdgeInsets.all(3),
                child: _ThemedPanel(
                  art: a,
                  look: lk,
                  name: 'button',
                  slice: const Rect.fromLTRB(48, 48, 112, 112),
                  child: const SizedBox.expand(),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(13),
                  child: Center(child: RawImage(image: img, width: 24, height: 24, filterQuality: FilterQuality.medium)),
                ),
              ),
            ]),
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
          child: SizedBox(width: 48, height: 48, child: Icon(icon, color: ink, size: 24, semanticLabel: label)),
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

class _WhirlIcon extends CustomPainter {
  const _WhirlIcon();

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF0F3147));
    c.translate(18, 18);
    c.scale(1, .72);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      p
        ..strokeWidth = 2 - i * .3
        ..color = const Color(0xFFC8E8FF).withValues(alpha: .95 - i * .22);
      final ring = Rect.fromCircle(center: Offset.zero, radius: 5.5 + i * 4.2);
      c.drawArc(ring, i * 1.7, 2.3, false, p);
      c.drawArc(ring, i * 1.7 + 3.14, 1.8, false, p);
    }
    c.drawCircle(Offset.zero, 2.6, Paint()..color = const Color(0xFF020A10));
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
  const _BoatBadge(
      {required this.art,
      required this.look,
      required this.tier,
      this.width = 40,
      this.deco = '',
      this.glow = true});
  final Art? art;
  final int look;
  final int tier;
  final double width;

  /// 이 장식(letters.dart의 decoStar 등)을 달고 그립니다. 빈 문자열이면 장식 없음.
  final String deco;

  /// 발광 층을 그립니다. 밝은 종이 위에서는 뿌옇게 보여 끕니다.
  final bool glow;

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
        return CustomPaint(
            size: size, painter: _BoatBadgePainter(layers.cast<ui.Image>(), k, deco: deco, glow: glow));
      },
    );
  }
}

class _BoatBadgePainter extends CustomPainter {
  _BoatBadgePainter(this.layers, this.k, {this.deco = '', this.glow = true});
  final List<ui.Image> layers;
  final double k;
  final String deco;
  final bool glow;

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..filterQuality = FilterQuality.medium;
    // 기준점은 배 밑에서 12 위, 그림 한가운데. 자리는 scene.dart의 _boat와 같습니다.
    const ox = 56.0, oy = 56.0;
    Rect src(ui.Image i) => Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble());
    final [glow, wake, boat] = layers;
    final wh = 70 * wake.height / wake.width, bh = 56 * boat.height / boat.width;
    c.scale(k);
    if (this.glow) c.drawImageRect(glow, src(glow), const Rect.fromLTWH(ox - 56, oy - 56, 112, 96), p);
    c.drawImageRect(wake, src(wake), Rect.fromLTWH(ox - 35, oy, 70, wh), p);
    c.drawImageRect(boat, src(boat), Rect.fromLTWH(ox - 28, oy + 12 - bh, 56, bh), p);
    if (deco == decoStar) drawSailStar(c, ox, oy + 4, 0, 1);
    if (deco == decoBell) drawBoatBell(c, ox, oy + 4, 0, 1, 0);
    if (deco == decoRabbit) drawSailRabbit(c, ox, oy + 4, 0, 1);
  }

  @override
  bool shouldRepaint(_BoatBadgePainter old) =>
      old.layers != layers || old.k != k || old.deco != deco || old.glow != glow;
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
              ValueListenableBuilder(
                valueListenable: game.deco,
                builder: (_, d, _) => _BoatBadge(
                    art: art, look: game.look.value, tier: game.boatTier, width: 44, deco: d),
              ),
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
        if (boat != null) '새 배 ${withObject(boat.name)} 얻었어요',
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


// ---------------------------------------------------------------- 강변 우체국(첫 편지)

/// 펼친 편지: letters 안 순서와, 답장인지.
/// card면 세 편을 잇는 엽서입니다.
/// [news]는 후일담 편지입니다. 이때 [letter]는 쓰지 않습니다.
typedef _Paper = ({int letter, bool reply, bool card, bool news});

/// 편지 진행 표시 그림: 첫 편지는 꼭짓점이 켜지는 별, 두 번째 편지는 하나씩 켜지는 방울 세 개,
/// 세 번째 편지는 달과 토끼 등([lamps]에 있는 것만 켜짐).
CustomPainter letterProgress(int letter, double value, {bool onPaper = false, int lamps = 0}) => switch (letter) {
      0 => _StarProgress(value, letters[0].goal, onPaper: onPaper),
      1 => _BellProgress(value, letters[1].goal, onPaper: onPaper),
      _ => _LampProgress(lamps, onPaper: onPaper),
    };

/// 진행 표시 그림의 폭(높이 [h]일 때).
double progressWidth(int letter, double h) => letter == 0 ? h : h * 1.45;

/// 모은 다리 그림 수.
int lampCount(int lamps) => (lamps & lampMoon != 0 ? 1 : 0) + (lamps & lampRabbit != 0 ? 1 : 0);

/// 한국어 낱말이 줄 끝에서 '똑같아/요.'처럼 쪼개지지 않게, 낱말 안 글자 사이에 단어 결합 문자(U+2060, 보이지 않음)를 넣습니다.
/// 줄은 띄어쓰기에서만 바뀝니다. 화면 읽기 프로그램에는 semanticsLabel로 원래 글을 줍니다.
String keepAll(String s) =>
    s.splitMapJoin(RegExp(r'\S+'), onMatch: (m) => m[0]!.split('').join('\u2060'), onNonMatch: (n) => n);

const paperColor = Color(0xFFF3E8CF);
const paperInk = Color(0xFF243549);
const paperSoft = Color(0xFF5E6C7E);

extension on _GameScreenState {
  /// 펼친 편지(한지 느낌의 종이). 편지에는 할 일과 진행도, 답장에는 선물(장식)이 함께 있습니다.
  Widget _paperCard(_Paper which) {
    final i = which.letter;
    final l = letters[i];
    final reply = which.reply;
    final done = game.isDone(i);
    final seen = game.replySeen(i);
    final moon = themes[ThemeId.moonlight.index];
    final paperImg = art?.of(moon, 'letter_paper');
    // 편지 머리 그림: 첫 편지는 별 그림, 두 번째는 풍경, 세 번째는 달과 토끼 등(코드 그림).
    final starImg = i == 0 ? art?.of(moon, 'star') : null;
    final head = starImg != null
        ? RawImage(image: starImg, width: 34, height: 34, filterQuality: FilterQuality.medium)
        : i > 0 && paperImg != null
            ? (i == 1
                ? const CustomPaint(size: Size(44, 54), painter: _ChimeHead())
                : CustomPaint(size: const Size(84, 42), painter: _LampHead(game.lamps.value, onPaper: true)))
            : null;
    Widget body(String text) =>
        Text(keepAll(text), semanticsLabel: text, style: const TextStyle(fontSize: 16, height: 1.65, color: paperInk));
    final progress = done
        ? '${l.doneText}. 다음 출발 때 답장이 와요.'
        : '${l.howTo}  (${game.progressOf(i).value}/${l.goal})';
    final label = Text(reply ? '답장이 왔어요' : '강변 우체국', style: const TextStyle(fontSize: 13, color: paperSoft));
    final letter = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (head != null) ...[
        // 편지 머리의 별(또는 풍경). 아직 채우지 못했으면 흐리게 보입니다.
        Center(child: Opacity(opacity: done || reply || i == 2 ? 1 : (i == 0 ? .32 : .5), child: head)),
        const SizedBox(height: 4),
        Center(child: label),
        const SizedBox(height: 2),
        Text(l.title, style: jua(26, paperInk), textAlign: TextAlign.center),
      ] else ...[
        Row(children: [
          Expanded(child: label),
          CustomPaint(
              size: Size(progressWidth(i, 22), 22),
              painter: letterProgress(i, done ? l.goal.toDouble() : 0, onPaper: true, lamps: game.lamps.value)),
        ]),
        const SizedBox(height: 6),
        Text(l.title, style: jua(26, paperInk)),
      ],
      const SizedBox(height: 14),
      Text(l.to, style: jua(19, paperInk)),
      const SizedBox(height: 6),
      if (!reply) body(l.body),
      if (reply || (done && seen)) ...[
        if (!reply) const SizedBox(height: 14),
        if (!reply) const Text('답장', style: TextStyle(fontSize: 13, color: paperSoft)),
        body(l.reply),
      ],
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerRight,
        child: Text('— ${l.from}', style: const TextStyle(fontSize: 14, color: paperSoft)),
      ),
      const SizedBox(height: 14),
      Container(height: 1, color: const Color(0x30243549)),
      const SizedBox(height: 12),
      if (l.deco.isEmpty && (reply || (done && seen))) ...[
        // 세 번째 편지의 선물은 배 장식이 아니라 엽서입니다.
        if (reply)
          Row(children: [
            CustomPaint(size: const Size(60, 42), painter: _PostcardPainter(art, game.lamp.value)),
            const SizedBox(width: 12),
            Expanded(child: _gift(l)),
          ])
        else ...[
          _postcardRow(l),
          if (game.newsSeen) ...[
            const SizedBox(height: 10),
            _newsRow(),
          ],
          const SizedBox(height: 10),
          _lampChoice(),
        ],
      ] else if (reply || (done && seen))
        Row(children: [
          _BoatBadge(
              art: art,
              look: game.look.value,
              tier: game.boatTier,
              width: 40,
              deco: l.deco,
              glow: false),
          const SizedBox(width: 6),
          Expanded(child: _gift(l)),
        ])
      else
        Row(children: [
          CustomPaint(
              size: Size(progressWidth(i, i == 0 ? 34 : 37), 34),
              painter: letterProgress(i, game.progressOf(i).value.toDouble(), onPaper: true, lamps: game.lamps.value)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(keepAll(progress), semanticsLabel: progress,
                style: const TextStyle(fontSize: 14, height: 1.4, color: paperInk)),
          ),
        ]),
    ]);
    final locked = reply ? null : game.lockedPractice;
    final go = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      reply ? _GoButton(l.go, _departAfterReply, autofocus: true) : _GoButton('출발하기', _start, autofocus: true),
      if (!reply && game.practiceLetter != null) ...[
        const SizedBox(height: 12),
        _LineButton(practiceLabel(game.practiceLetter!), _startPractice),
      ],
      if (locked != null) ...[
        const SizedBox(height: 10),
        Text('${sections[locked].name}에 한 번 닿으면 거기서부터 연습할 수 있어요.',
            style: TextStyle(fontSize: 13, color: paperImg == null ? paperSoft : soft), textAlign: TextAlign.center),
      ],
    ]);
    return _sheet(letter, go);
  }
}

extension on _GameScreenState {
  /// 편지지 위에 [letter]를 얹고 아래에 버튼을 둡니다.
  Widget _sheet(Widget letter, Widget go) {
    final paperImg = art?.of(themes[ThemeId.moonlight.index], 'letter_paper');
    Widget fold(Color color) => TextButton(
          onPressed: _closePaper,
          style: TextButton.styleFrom(foregroundColor: color, minimumSize: const Size.fromHeight(44)),
          child: const Text('접어 두기', style: TextStyle(fontSize: 15)),
        );
    if (paperImg == null) {
      // 그림이 없을 때(테스트, 읽기 실패): 단색 종이 카드 안에 버튼까지 둡니다.
      return Container(
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
        decoration: BoxDecoration(
          color: paperColor,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFE2D3B0)),
          boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 40, offset: Offset(0, 16))],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          letter,
          const SizedBox(height: 18),
          go,
          const SizedBox(height: 6),
          fold(paperSoft),
        ]),
      );
    }
    // 편지지 그림 위에 글을 얹고, 버튼은 종이 아래 강물 위에 둡니다.
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _LetterPaper(image: paperImg, child: letter),
        const SizedBox(height: 12),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: go),
        const SizedBox(height: 4),
        fold(soft),
      ]),
    );
  }

  /// 후일담 편지. 이미 읽은 뒤에는 세 번째 편지 안에서 다시 펼칩니다.
  Widget _newsPaper() {
    const n = nightBoatStory;
    final star = art?.of(themes[ThemeId.moonlight.index], 'star');
    return _sheet(
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (star != null)
          Center(child: RawImage(image: star, width: 34, height: 34, filterQuality: FilterQuality.medium)),
        const SizedBox(height: 4),
        const Text('안부 편지', style: TextStyle(fontSize: 13, color: paperSoft), textAlign: TextAlign.center),
        const SizedBox(height: 2),
        Text(n.title, style: jua(26, paperInk), textAlign: TextAlign.center),
        const SizedBox(height: 14),
        Text(keepAll(n.body),
            semanticsLabel: n.body, style: const TextStyle(fontSize: 16, height: 1.65, color: paperInk)),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: Text('— ${n.from}', style: const TextStyle(fontSize: 14, color: paperSoft)),
        ),
      ]),
      _GoButton(game.newsPending ? n.go : '출발하기', _departAfterNews, autofocus: true),
    );
  }

  /// 읽은 후일담을 다시 펼치는 줄.
  Widget _newsRow() => Semantics(
        button: true,
        label: '안부 편지. ${nightBoatStory.title}. 다시 읽기',
        excludeSemantics: true,
        child: InkWell(
          onTap: _openNews,
          child: Row(children: [
            const CustomPaint(size: Size(60, 42), painter: _NightBoatIcon()),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(nightBoatStory.title, style: jua(18, paperInk)),
                const SizedBox(height: 2),
                const Text('안부 편지 다시 읽기', style: TextStyle(fontSize: 13, color: paperSoft)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: paperSoft),
          ]),
        ),
      );

  /// 답장과 함께 온 선물 이름과 설명.
  Widget _gift(LetterSpec l) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('선물 · ${l.reward}', style: jua(18, paperInk)),
        const SizedBox(height: 2),
        Text(keepAll(l.rewardNote), semanticsLabel: l.rewardNote, style: const TextStyle(fontSize: 13, color: paperSoft)),
      ]);

  /// 받은 엽서. 누르면 크게 펼칩니다.
  Widget _postcardRow(LetterSpec l) => Semantics(
        button: true,
        label: '${l.reward}. 눌러서 펼쳐 보기',
        excludeSemantics: true,
        child: InkWell(
          onTap: _openCard,
          child: Row(children: [
            ValueListenableBuilder(
              valueListenable: game.lamp,
              builder: (_, v, _) => CustomPaint(size: const Size(60, 42), painter: _PostcardPainter(art, v)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.reward, style: jua(18, paperInk)),
                const SizedBox(height: 2),
                const Text('눌러서 펼쳐 보기', style: TextStyle(fontSize: 13, color: paperSoft)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: paperSoft),
          ]),
        ),
      );

  /// 다리에 걸 등 고르기. 그림이 하나뿐이면 반대쪽 그림이 남았다고 알려 줍니다.
  Widget _lampChoice() {
    return ListenableBuilder(
      listenable: Listenable.merge([game.lamp, game.lamps]),
      builder: (_, _) {
        final have = game.lamps.value;
        final left = lampNames[RiverGame.allLamps - have];
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            const Padding(
              padding: EdgeInsets.only(right: 10),
              child: Text('다리에 건 등', style: TextStyle(fontSize: 14, color: paperSoft)),
            ),
            for (final v in lampNames.keys)
              if (have & v != 0)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Semantics(
                    button: true,
                    selected: game.lamp.value == v,
                    label: '다리에 ${lampNames[v]} 등 걸기',
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: () => game.setLamp(v),
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 44,
                        height: 44,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              width: 2, color: game.lamp.value == v ? const Color(0xFFB9741F) : const Color(0x00000000)),
                        ),
                        child: CustomPaint(painter: _LampDisc(v)),
                      ),
                    ),
                  ),
                ),
          ]),
          if (left != null) ...[
            const SizedBox(height: 6),
            Text(keepAll('$left 그림이 남았어요. 둘 다 모으면 달토끼배를 받아요.'),
                semanticsLabel: '$left 그림이 남았어요. 둘 다 모으면 달토끼배를 받아요.',
                style: const TextStyle(fontSize: 13, height: 1.4, color: paperSoft)),
          ],
        ]);
      },
    );
  }

  /// 세 편을 잇는 마지막 장면: 별이 켜진 집, 풍경, 내가 고른 등이 걸린 다리가 엽서 한 장에 담깁니다.
  Widget _postcard() {
    const note = '별이 켜진 창, 다시 울리는 풍경,\n그리고 뱃사공님이 고른 등.\n다음에도 이 강에서 만나요.';
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
          decoration: BoxDecoration(
            color: paperColor,
            borderRadius: BorderRadius.circular(6),
            boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 40, offset: Offset(0, 16))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(
              image: true,
              label: '밤 강가 그림. 왼쪽에 별이 켜진 집, 오른쪽에 풍경이 달린 처마, 가운데에 ${lampNames[game.lamp.value] ?? ''} 등이 걸린 다리가 있고, '
                  '강가의 아이가 종이배를 띄웁니다.',
              child: AspectRatio(
                aspectRatio: 360 / 252,
                child: CustomPaint(painter: _PostcardPainter(art, game.lamp.value)),
              ),
            ),
            const SizedBox(height: 14),
            Text('강가에서 온 엽서', style: jua(22, paperInk), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(keepAll(note),
                semanticsLabel: note,
                style: const TextStyle(fontSize: 16, height: 1.6, color: paperInk),
                textAlign: TextAlign.center),
          ]),
        ),
        const SizedBox(height: 14),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: _GoButton('출발하기', _start, autofocus: true)),
        const SizedBox(height: 4),
        TextButton(
          onPressed: _closePaper,
          style: TextButton.styleFrom(foregroundColor: soft, minimumSize: const Size.fromHeight(44)),
          child: const Text('접어 두기', style: TextStyle(fontSize: 15)),
        ),
      ]),
    );
  }
}

/// 엽서 그림. 360×252 크기로 그리고 칸에 맞춰 줄입니다. 그림 파일이 없으면 코드 그림으로 그립니다.
class _PostcardPainter extends CustomPainter {
  const _PostcardPainter(this.art, this.lamp);
  final Art? art;
  final int lamp;

  @override
  void paint(Canvas c, Size s) {
    const w = 360.0, h = 252.0, shore = 128.0;
    c.save();
    c.clipRect(Offset.zero & s);
    c.scale(s.width / w, s.height / h);
    final a = art;
    final p = Paint()..filterQuality = FilterQuality.medium;
    void img(ui.Image i, Rect dst, {double alpha = 1}) => c.drawImageRect(
        i, Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble()), dst, p..color = Color.fromRGBO(255, 255, 255, alpha));

    // 하늘과 달, 별
    c.drawRect(
        const Rect.fromLTWH(0, 0, w, shore),
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, shore),
              const [Color(0xFF0E1A38), Color(0xFF26345E), Color(0xFF4A4A78)], const [0, .65, 1]));
    for (var i = 0; i < 26; i++) {
      final x = (i * 73.0 + 19) % w, y = (i * 41.0 + 7) % 84;
      c.drawCircle(Offset(x, y), i % 5 == 0 ? 1.3 : .8, Paint()..color = Color.fromRGBO(255, 240, 210, i % 3 == 0 ? .85 : .45));
    }
    drawGlow(c, 214, 34, 44, .5);
    c.drawCircle(const Offset(214, 34), 14, Paint()..color = const Color(0xFFFFEFC4));
    // 건너편 산
    c.drawPath(
        Path()
          ..moveTo(0, shore)
          ..quadraticBezierTo(60, 78, 128, 112)
          ..quadraticBezierTo(190, 82, 250, 108)
          ..quadraticBezierTo(310, 84, w, 104)
          ..lineTo(w, shore)
          ..close(),
        Paint()..color = const Color(0xFF1B2447));
    // 강물
    c.drawRect(
        const Rect.fromLTWH(0, shore, w, h - shore),
        Paint()
          ..shader = ui.Gradient.linear(const Offset(0, shore), const Offset(0, h),
              const [Color(0xFF2B3A66), Color(0xFF12294A), Color(0xFF0A1C36)], const [0, .4, 1]));
    if (a != null) {
      c.save();
      c.clipRect(const Rect.fromLTWH(0, shore, w, h - shore));
      img(a.of(themes[0], 'water'), const Rect.fromLTWH(0, shore, w, w * 1.7), alpha: .55);
      c.restore();
      img(a.of(themes[0], 'moon_reflection'), const Rect.fromLTWH(180, shore + 34, 68, 46), alpha: .7);
    } else {
      drawGlow(c, 214, shore + 50, 30, .4);
    }

    // 다리와, 내가 고른 등
    const bridge = Rect.fromLTWH(46, 82, 300, 300 * 212 / 1400);
    if (a != null) {
      img(a.of(themes[2], 'bridge'), bridge);
    } else {
      c.drawArc(const Rect.fromLTWH(46, 96, 300, 90), math.pi * 1.08, math.pi * .84, false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9
            ..color = const Color(0xFF9C3428));
    }
    drawHangingLamp(c, bridge.center.dx, bridge.top + bridge.height * .56, lamp, 0, r: 13);
    drawGlow(c, bridge.center.dx, shore + 42, 26, .35);

    // 왼쪽 강가: 별이 켜진 집
    c.drawPath(
        Path()
          ..moveTo(0, 142)
          ..quadraticBezierTo(70, 134, 112, 162)
          ..quadraticBezierTo(150, 190, 138, 214)
          ..quadraticBezierTo(120, 240, 96, h)
          ..lineTo(0, h)
          ..close(),
        Paint()..color = const Color(0xFF14261F));
    c.drawPath(
        Path()
          ..moveTo(0, 142)
          ..quadraticBezierTo(70, 134, 112, 162)
          ..quadraticBezierTo(150, 190, 138, 214)
          ..quadraticBezierTo(120, 240, 96, h),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0x5596BEAA));
    drawGlow(c, 54, 132, 50, .5);
    if (a != null) {
      img(a.of(themes[0], 'house_on'), const Rect.fromLTWH(4, 72, 100, 100 * houseArtH / houseArtW));
      img(a.of(themes[0], 'reeds'), const Rect.fromLTWH(-14, 176, 56, 82));
    } else {
      drawStarHouse(c, 54, 122, 1, 0, scale: 1.7);
    }

    // 강 쪽으로 종이배를 띄우는 아이
    _child(c, 122, 196);
    c.drawOval(const Rect.fromLTWH(148, 205, 40, 8),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x88CFE6F5));
    c.save();
    c.translate(155, 191);
    const _MiniBoat().paint(c, const Size(26, 20));
    c.restore();

    // 오른쪽 앞: 처마와 풍경
    c.save();
    c.translate(286, 62);
    c.scale(1.5);
    drawChimeEave(c, 0, 0, 56, .1, true);
    c.restore();
    c.restore();
  }

  /// 강가에 쪼그려 앉아 두 손을 내민 아이의 뒷그림자.
  void _child(Canvas c, double x, double y) {
    drawGlow(c, x + 14, y + 2, 20, .3);
    c.drawPath(
        Path()
          ..moveTo(x - 10, y + 14)
          ..quadraticBezierTo(x - 12, y - 6, x, y - 8)
          ..quadraticBezierTo(x + 11, y - 6, x + 11, y + 14)
          ..close(),
        Paint()..color = const Color(0xFFD98A5A));
    c.drawLine(
        Offset(x + 5, y - 1),
        Offset(x + 20, y + 5),
        Paint()
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFC57848));
    c.drawCircle(Offset(x + 21, y + 5.5), 2, Paint()..color = const Color(0xFFF2CFA8));
    c.drawCircle(Offset(x + 2, y - 14), 7, Paint()..color = const Color(0xFFF2CFA8));
    c.drawPath(
        Path()
          ..addArc(Rect.fromCircle(center: Offset(x + 1, y - 15), radius: 7.6), math.pi * .72, math.pi * 1.08)
          ..close(),
        Paint()..color = const Color(0xFF2A2230));
  }

  @override
  bool shouldRepaint(_PostcardPainter old) => old.art != art || old.lamp != lamp;
}

/// 편지지 그림(letter_paper, 4:5) 위에 글을 얹습니다.
///
/// 글은 그림의 권장 영역(가로 12~88%, 세로 12~76%) 안에 둡니다. 글이 길거나 글자를 크게 키워 넘치면
/// 무늬 없는 가운데 부분만 세로로 늘립니다. 아래쪽 종이배·연꽃 그림과 위쪽 접힌 모서리는 비율 그대로입니다.
class _LetterPaper extends StatelessWidget {
  const _LetterPaper({required this.image, required this.child});
  final ui.Image image;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, box) {
      final w = box.maxWidth;
      final h0 = w * image.height / image.width;
      return CustomPaint(
        painter: _LetterPaperPainter(image),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: h0),
          child: Padding(
            padding: EdgeInsets.fromLTRB(w * .13, h0 * .085, w * .13, h0 * .25),
            child: child,
          ),
        ),
      );
    });
  }
}

class _LetterPaperPainter extends CustomPainter {
  const _LetterPaperPainter(this.image);
  final ui.Image image;

  @override
  void paint(Canvas c, Size size) {
    final iw = image.width.toDouble(), ih = image.height.toDouble();
    final s = size.width / iw;
    // 종이 그림자. 그림 바깥의 투명 여백(약 3%)을 뺀 종이 모양에 맞춥니다.
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTRB(size.width * .05, size.height * .05, size.width * .95, size.height * .97), const Radius.circular(8)),
        Paint()
          ..color = const Color(0x8C000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
    c.save();
    c.scale(s);
    // 가운데(가로 15~85%, 세로 20~62%)만 늘어나는 9조각 그리기. 크기가 원래 비율이면 늘어나지 않습니다.
    c.drawImageNine(image, Rect.fromLTRB(iw * .15, ih * .2, iw * .85, ih * .62),
        Rect.fromLTWH(0, 0, iw, size.height / s), Paint()..filterQuality = FilterQuality.medium);
    c.restore();
  }

  @override
  bool shouldRepaint(_LetterPaperPainter old) => old.image != image;
}

/// 메뉴의 접힌 편지. 누르면 편지(또는 답장)를 펼칩니다.
class _LetterChip extends StatelessWidget {
  const _LetterChip({required this.game, required this.letter, required this.onOpen});
  final RiverGame game;
  final int letter;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l = letters[letter];
    final n = game.progressOf(letter).value;
    final news = game.newsPending;
    final pending = news || game.pendingReply == letter;
    final (title, sub) = news
        ? ('안부 편지가 왔어요', '${nightBoatStory.title} · 펼쳐 보세요')
        : pending
        ? ('답장이 왔어요', '${l.title} · 펼쳐 보세요')
        : game.isDone(letter)
            ? (l.title, letter == 2 && game.lampLeft ? '완성 · 반대쪽 그림이 하나 남았어요' : '완성 · ${l.doneNote}')
            : ('편지 한 통이 와 있어요', '${l.title} · ${l.unit} $n/${l.goal}');
    return Semantics(
      button: true,
      label: '$title. $sub',
      excludeSemantics: true,
      child: Material(
        color: paperColor,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Row(children: [
              if (news)
                const CustomPaint(size: Size(44, 32), painter: _NightBoatIcon())
              else
                CustomPaint(
                  size: Size(progressWidth(letter, letter == 0 ? 30 : 28), 30),
                  painter: letterProgress(letter, n.toDouble(), onPaper: true, lamps: game.lamps.value)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: jua(17, paperInk)),
                  const SizedBox(height: 2),
                  Text(sub, style: const TextStyle(fontSize: 13, color: paperSoft)),
                ]),
              ),
              if (pending)
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: const BoxDecoration(color: Color(0xFFE5432F), shape: BoxShape.circle),
                ),
              const Icon(Icons.chevron_right_rounded, color: paperSoft),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 편지지와 메뉴에 쓰는 작은 밤배 그림.
class _NightBoatIcon extends CustomPainter {
  const _NightBoatIcon();

  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(6)));
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF16304A));
    c.translate(s.width / 2, s.height * .74);
    c.scale(s.width / 88);
    drawNightBoat(c, 0, 0, 0);
    c.restore();
  }

  @override
  bool shouldRepaint(_NightBoatIcon old) => false;
}

/// 결과 화면의 소식 한 줄(나루가 자람, 안부 편지).
class _NewsRow extends StatelessWidget {
  const _NewsRow({required this.icon, required this.title, required this.sub});
  final CustomPainter icon;
  final String title, sub;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$title. $sub',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
          decoration: BoxDecoration(color: const Color(0x1AFFE6A0), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            SizedBox(
              width: 58,
              height: 46,
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: CustomPaint(size: icon is _LanternIcon ? const Size(40, 40) : const Size(58, 42), painter: icon),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: jua(18, cream)),
                const SizedBox(height: 2),
                Text(sub, style: const TextStyle(fontSize: 13, color: muted)),
              ]),
            ),
          ]),
        ),
      );
}

/// 게임 오버 화면의 편지 줄: 남은 수, 또는 이번 판에 편지를 완성했다는 소식.
class _LetterResult extends StatelessWidget {
  const _LetterResult({required this.game, required this.letter});
  final RiverGame game;
  final int letter;

  @override
  Widget build(BuildContext context) {
    final l = letters[letter];
    final n = game.progressOf(letter).value;
    // 세 번째 편지를 끝낸 뒤 반대쪽 그림을 모으는 판
    final extra = game.runLamps;
    final done = extra ? game.lamps.value != game.lampsAtStart : game.justDone(letter);
    // 두 번째와 세 번째 편지는 정해진 구간에서만 채울 수 있습니다. 그곳에 닿지 못한 판에는 어디로 가면 되는지 알려 줍니다.
    final notThere = letter > 0 && !done && (letter == 2 || n == game.bellsAtStart) && game.dist < sectionStarts[letter];
    final place = '${sections[letter].name}(${sectionStarts[letter].toInt()}m)';
    final leftLamp = lampNames[RiverGame.allLamps - game.lamps.value];
    final text = done
        ? (extra ? '달과 토끼를 모두 모았어요' : l.doneText)
        : extra
            ? '$place 다리에서 $leftLamp 쪽으로 지나가면 달토끼배를 받아요.'
            : notThere
                ? '$place까지 가면 ${letter == 1 ? '방울 달린 등불이' : '달과 토끼가 뜬 다리가'} 나와요.'
                : l.needText(l.goal - n);
    final next = extra ? '달토끼배를 받았어요' : '다음 출발 때 답장이 와요';
    return Semantics(
      label: done ? '$text. $next' : text,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
        decoration: BoxDecoration(
          color: done ? const Color(0x1AFFE6A0) : const Color(0x0DFFFFFF),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          if (done)
            CustomPaint(size: const Size(58, 46), painter: switch (letter) {
              0 => const _StarWindowIcon(),
              1 => const _ChimeIcon(),
              _ => _LampHead(game.lamps.value),
            })
          else
            CustomPaint(
                size: Size(progressWidth(letter, letter == 0 ? 34 : 31), 34),
                painter: letterProgress(letter, n.toDouble(), lamps: game.lamps.value)),
          const SizedBox(width: 10),
          Expanded(
            child: done
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(text, style: jua(18, cream)),
                    const SizedBox(height: 2),
                    Text(next, style: const TextStyle(fontSize: 13, color: muted)),
                  ])
                : Text(keepAll(text), style: const TextStyle(fontSize: 14, height: 1.35, color: soft)),
          ),
        ]),
      ),
    );
  }
}

/// 메뉴의 장식 고르기(받은 장식이 하나라도 있으면 보입니다). 한 번에 하나만 답니다.
class _DecoPicker extends StatelessWidget {
  const _DecoPicker({required this.game});
  final RiverGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: game.deco,
      builder: (_, d, _) {
        Widget chip(String value, String label, CustomPainter? icon) {
          final on = d == value;
          return Semantics(
            button: true,
            selected: on,
            label: '장식 $label',
            excludeSemantics: true,
            child: Material(
              color: on ? const Color(0x33FFD27A) : const Color(0x0DFFFFFF),
              shape: StadiumBorder(side: BorderSide(color: on ? glow : const Color(0x22FFFFFF))),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => game.setDeco(value),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (icon != null) ...[CustomPaint(size: const Size(18, 18), painter: icon), const SizedBox(width: 6)],
                      Flexible(child: Text(label, style: TextStyle(fontSize: 14, color: on ? cream : soft))),
                    ]),
                  ),
                ),
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            const Padding(
              padding: EdgeInsets.only(left: 4, right: 2),
              child: Text('장식', style: TextStyle(fontSize: 14, color: muted)),
            ),
            chip('', '없음', null),
            for (final v in game.decoChoices)
              chip(v, decoNames[v]!, switch (v) {
                decoStar => const _StarProgress(5, 5),
                decoBell => const _BellProgress(1, 1),
                _ => const _LampDisc(lampRabbit),
              }),
          ]),
        );
      },
    );
  }
}

/// 방울 진행 표시: [goal]개의 방울이 하나씩 켜집니다(소수면 마지막 방울이 서서히 켜짐).
class _BellProgress extends CustomPainter {
  const _BellProgress(this.value, this.goal, {this.onPaper = false});
  final double value;
  final int goal;
  final bool onPaper;

  @override
  void paint(Canvas c, Size s) {
    final gap = s.width / goal;
    final r = math.min(gap * .4, s.height * .28);
    final top = (s.height - r * 2.45) / 2;
    for (var i = 0; i < goal; i++) {
      final k = (value - i).clamp(0.0, 1.0);
      final x = gap * (i + .5);
      if (k < 1) {
        // 아직 찾지 못한 방울: 윤곽만.
        final y = top + r * .7;
        c.drawPath(
            Path()
              ..moveTo(x - r * .5, y + r * .15)
              ..quadraticBezierTo(x - r * .62, y + r * 1.25, x - r, y + r * 1.75)
              ..lineTo(x + r, y + r * 1.75)
              ..quadraticBezierTo(x + r * .62, y + r * 1.25, x + r * .5, y + r * .15)
              ..quadraticBezierTo(x, y - r * .2, x - r * .5, y + r * .15),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6
              ..color = onPaper ? const Color(0xA0603F1E) : const Color(0x99FFE2A8));
      }
      if (k > 0) drawHangingBell(c, x, top, 0, k, r: r);
    }
  }

  @override
  bool shouldRepaint(_BellProgress old) => old.value != value || old.goal != goal || old.onPaper != onPaper;
}

/// 달과 토끼 등 진행 표시. 모은 그림만 켜집니다.
class _LampProgress extends CustomPainter {
  const _LampProgress(this.lamps, {this.onPaper = false});
  final int lamps;
  final bool onPaper;

  @override
  void paint(Canvas c, Size s) {
    final r = math.min(s.width * .225, s.height * .42);
    for (final (x, v) in [(s.width * .25, lampMoon), (s.width * .75, lampRabbit)]) {
      if (lamps & v != 0 || onPaper) {
        drawLampDisc(c, x, s.height / 2, r, v, lamps & v != 0 ? 1 : .42);
      } else {
        drawLampOutline(c, x, s.height / 2, r, v);
      }
    }
  }

  @override
  bool shouldRepaint(_LampProgress old) => old.lamps != lamps || old.onPaper != onPaper;
}

/// 편지지 머리와 결과 화면의 달·토끼 등. 모은 그림은 밝고, 아직인 그림은 흐립니다.
class _LampHead extends CustomPainter {
  const _LampHead(this.lamps, {this.onPaper = false});
  final int lamps;
  final bool onPaper;

  @override
  void paint(Canvas c, Size s) {
    final r = math.min(s.height * .44, s.width * .22);
    for (final (x, v) in [(s.width * .24, lampMoon), (s.width * .76, lampRabbit)]) {
      final on = lamps & v != 0;
      if (on) drawGlow(c, x, s.height / 2, r * 1.8, .5);
      on || onPaper ? drawLampDisc(c, x, s.height / 2, r, v, on ? 1 : .5) : drawLampOutline(c, x, s.height / 2, r, v);
    }
  }

  @override
  bool shouldRepaint(_LampHead old) => old.lamps != lamps || old.onPaper != onPaper;
}

/// 그림 하나짜리 둥근 등(고르기 버튼용).
class _LampDisc extends CustomPainter {
  const _LampDisc(this.lamp);
  final int lamp;

  @override
  void paint(Canvas c, Size s) => drawLampDisc(c, s.width / 2, s.height / 2, s.shortestSide / 2, lamp, 1);

  @override
  bool shouldRepaint(_LampDisc old) => old.lamp != lamp;
}

/// 편지지 머리의 풍경(두 번째 편지).
class _ChimeHead extends CustomPainter {
  const _ChimeHead();

  @override
  void paint(Canvas c, Size s) => drawHangingBell(c, s.width / 2, 0, 0, 1, r: s.height * .165, fish: true);

  @override
  bool shouldRepaint(_ChimeHead old) => false;
}

/// 소리를 되찾은 풍경 아이콘(게임 오버 화면).
class _ChimeIcon extends CustomPainter {
  const _ChimeIcon();

  @override
  void paint(Canvas c, Size s) {
    // 강가의 처마 그림(drawChimeEave)은 이 칸보다 커서 옆 글자를 가립니다. 풍경만 그립니다.
    drawHangingBell(c, s.width / 2, 0, .1, 1, r: s.height * .16, fish: true, glow: .35);
  }

  @override
  bool shouldRepaint(_ChimeIcon old) => false;
}

/// 다섯 꼭짓점 별 진행 표시. [value]개의 꼭짓점이 켜집니다(소수면 마지막 꼭짓점이 서서히 켜짐).
class _StarProgress extends CustomPainter {
  const _StarProgress(this.value, this.goal, {this.onPaper = false});
  final double value;
  final int goal;
  final bool onPaper;

  @override
  void paint(Canvas c, Size s) {
    final cx = s.width / 2, cy = s.height / 2 + s.height * .04, r = s.width * .48;
    Offset at(double a, double rr) => Offset(cx + math.cos(a) * rr, cy + math.sin(a) * rr);
    final base = Paint()..color = onPaper ? const Color(0x1F603F1E) : const Color(0x26FFFFFF);
    c.drawPath(starPath(cx, cy, r), base);
    for (var i = 0; i < 5; i++) {
      final k = (value - i).clamp(0.0, 1.0);
      if (k <= 0) continue;
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      final kite = Path()
        ..moveTo(cx, cy)
        ..lineTo(at(a - math.pi / 5, r * .45).dx, at(a - math.pi / 5, r * .45).dy)
        ..lineTo(at(a, r).dx, at(a, r).dy)
        ..lineTo(at(a + math.pi / 5, r * .45).dx, at(a + math.pi / 5, r * .45).dy)
        ..close();
      c.drawPath(kite, Paint()..color = Color.lerp(const Color(0x00FFC94D), const Color(0xFFFFC94D), k)!);
    }
    c.drawPath(
        starPath(cx, cy, r),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..strokeJoin = StrokeJoin.round
          ..color = onPaper ? const Color(0xFF9C7A4E) : const Color(0xCCFFE2A8));
  }

  @override
  bool shouldRepaint(_StarProgress old) => old.value != value || old.goal != goal || old.onPaper != onPaper;
}

/// 별이 켜진 창문 집 아이콘(게임 오버 화면).
class _StarWindowIcon extends CustomPainter {
  const _StarWindowIcon();

  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.height / 48);
    drawStarHouse(c, 29, 26, 1, 0);
    c.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
