// 등불 엽서: 문구를 골라 그림 한 장으로 만들고, 휴대폰의 공유 창으로 보냅니다.
//
// 서버를 쓰지 않습니다. 누구에게 보냈는지, 무엇을 골랐는지 앱은 저장하지 않습니다.
// 보내지 않아도 아무 표시가 없고, 보내 달라고 권하지도 않습니다(docs/game-design.md의 '숙제를 만들지 않기').
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'card_file_web.dart' if (dart.library.io) 'card_file_io.dart';
import 'launch.dart';
import 'paint.dart';

export 'card_file_web.dart' if (dart.library.io) 'card_file_io.dart';

/// 준비된 문구. 상대에게 바라는 것이 없는 말로만 씁니다. 줄바꿈은 엽서 그림에서의 줄입니다.
const cardPhrases = [
  '지친 하루였다면\n잠시 쉬어가도 괜찮아요.',
  '오늘 하루도\n응원해요.',
  '문득 생각나서\n온기를 보내요.',
  '인연이 되어 주어\n고마워요.',
  '오늘 밤, 그 강에\n등 하나 켜 둘게요.',
];

/// 엽서의 기준 크기(4:5)와 내보내는 그림의 폭(px).
const cardSize = Size(928, 1160);
const cardPixelWidth = 1080;

/// 보낸 결과. [saved]는 공유 창이 없는 브라우저에서 파일로 받은 경우입니다.
enum CardSent { sent, cancelled, saved }

typedef CardSender = Future<CardSent> Function(Uint8List png, Rect origin);

/// 휴대폰의 공유 창을 엽니다. [origin]은 아이패드에서 공유 창이 붙을 버튼의 자리입니다.
Future<CardSent> shareCard(Uint8List png, Rect origin) async {
  final file = await cardFile(png);
  ShareParams params({required bool download}) => ShareParams(
        files: [file],
        fileNameOverrides: const ['river-lantern.png'],
        sharePositionOrigin: origin,
        downloadFallbackEnabled: download,
      );
  try {
    final r = await SharePlus.instance.share(params(download: false));
    return r.status == ShareResultStatus.dismissed ? CardSent.cancelled : CardSent.sent;
  } catch (_) {
    if (!kIsWeb) rethrow;
    await SharePlus.instance.share(params(download: true));
    return CardSent.saved;
  }
}

/// 엽서 한 장을 [cardSize] 좌표로 그립니다. 그림을 읽지 못했으면 코드로 그립니다.
void paintLanternCard(Canvas c, LaunchArt? art, String phrase) {
  final w = cardSize.width, h = cardSize.height;
  c.save();
  c.clipRect(Offset.zero & cardSize);
  c.drawRect(Offset.zero & cardSize, Paint()..color = launchNavy);
  if (art != null) {
    // 세로로 긴 시작 화면에서 위쪽(버드나무)과 아래쪽(갈대, 연꽃)을 이어 붙입니다. 가운데는 물뿐이라 서서히 섞습니다.
    final river = art.layer('river_clean');
    const cut = 560.0, blend = 120.0;
    final p = Paint()..filterQuality = FilterQuality.medium;
    c.drawImageRect(river, Rect.fromLTWH(0, 0, w, cut + blend), Rect.fromLTWH(0, 0, w, cut + blend), p);
    final low = Rect.fromLTRB(0, cut, w, h);
    c.saveLayer(low, Paint());
    c.drawImageRect(river, low.shift(Offset(0, launchSize.height - h)), low, p);
    c.drawRect(
        low,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(
              const Offset(0, cut), const Offset(0, cut + blend), const [Color(0x00FFFFFF), Color(0xFFFFFFFF)]));
    c.restore();
    c.save();
    c.translate(w * .5, 24);
    c.scale(.86);
    c.translate(-468, -66);
    art.drawLayer(c, 'moon_reflection');
    c.restore();
    // 등불을 실은 배와 물에 비친 빛
    c.save();
    c.translate(w / 2, 642);
    c.scale(.8);
    c.translate(-461, -722);
    for (final n in const [
      'ripple', 'glint_01', 'glint_02', 'glint_03', 'glint_04', 'glint_05', //
      'lantern_glow', 'boat_back', 'lantern', 'boat_front', 'firefly_02', 'firefly_03', 'firefly_04', 'firefly_05',
    ]) {
      art.drawLayer(c, n);
    }
    c.restore();
  } else {
    c.save();
    c.translate(w / 2, 930);
    c.scale(6);
    drawBoat(c, 0, 0, 0, 1, 0);
    c.restore();
    drawLantern(c, w / 2, 790, 7, 0);
  }

  void text(String s, double y, TextStyle style) {
    final tp = TextPainter(
        text: TextSpan(text: s, style: style), textAlign: TextAlign.center, textDirection: TextDirection.ltr)
      ..layout(maxWidth: w - 120);
    tp.paint(c, Offset((w - tp.width) / 2, y - tp.height / 2));
    tp.dispose();
  }

  const shade = [Shadow(color: Color(0xE6020F24), blurRadius: 18), Shadow(color: Color(0xE6020F24), blurRadius: 6)];
  text(phrase, 520, const TextStyle(fontFamily: 'Jua', fontSize: 62, height: 1.34, color: Color(0xFFFFF1D2), shadows: shade));
  text('강물 등불', 1110, const TextStyle(fontFamily: 'Jua', fontSize: 34, color: Color(0xCCFFE2A8), shadows: shade));
  c.restore();
}

/// 엽서를 PNG로 만듭니다.
Future<Uint8List> renderLanternCard(LaunchArt? art, String phrase) async {
  final rec = ui.PictureRecorder();
  final k = cardPixelWidth / cardSize.width;
  paintLanternCard(Canvas(rec)..scale(k), art, phrase);
  final pic = rec.endRecording();
  final img = await pic.toImage(cardPixelWidth, (cardSize.height * k).round());
  pic.dispose();
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  if (data == null) throw StateError('엽서를 그림으로 만들지 못함');
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

class _CardPainter extends CustomPainter {
  const _CardPainter(this.art, this.phrase);
  final LaunchArt? art;
  final String phrase;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / cardSize.width);
    paintLanternCard(canvas, art, phrase);
  }

  @override
  bool shouldRepaint(_CardPainter old) => old.art != art || old.phrase != phrase;
}

/// 엽서를 고르고 보내는 화면.
class LanternCardPage extends StatefulWidget {
  const LanternCardPage({super.key, this.send = shareCard, this.load = LaunchArt.load});
  final CardSender send;
  final Future<LaunchArt?> Function() load;

  @override
  State<LanternCardPage> createState() => _LanternCardPageState();
}

class _LanternCardPageState extends State<LanternCardPage> {
  final _sendKey = GlobalKey();
  LaunchArt? _art;
  bool _ready = false, _busy = false;
  int _picked = 0;
  String _note = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    LaunchArt? a;
    try {
      a = await widget.load();
    } catch (_) {
      // 그림을 읽지 못하면 코드로 그린 엽서를 씁니다.
    }
    if (!mounted) return a?.dispose();
    setState(() {
      _art = a;
      _ready = true;
    });
  }

  @override
  void dispose() {
    // 보내는 중에 화면을 닫으면 그리기가 끝난 뒤에 _send가 치웁니다.
    if (!_busy) _art?.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy || !_ready) return;
    setState(() {
      _busy = true;
      _note = '';
    });
    var note = '';
    try {
      final box = _sendKey.currentContext!.findRenderObject()! as RenderBox;
      final origin = box.localToGlobal(Offset.zero) & box.size;
      final png = await renderLanternCard(_art, cardPhrases[_picked]);
      note = switch (await widget.send(png, origin)) {
        CardSent.sent => '등불이 흘러가고 있어요.',
        CardSent.saved => '공유 창을 열 수 없어 그림 파일로 저장했어요.',
        CardSent.cancelled => '',
      };
    } catch (_) {
      note = '공유 창을 열지 못했어요. 다시 눌러 주세요.';
    }
    _busy = false;
    if (!mounted) return _art?.dispose();
    setState(() => _note = note);
  }

  @override
  Widget build(BuildContext context) {
    const cream = Color(0xFFFFE2A8), soft = Color(0xFFB9CEDA);
    return Scaffold(
      backgroundColor: const Color(0xFF06121B),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: LayoutBuilder(
              builder: (_, box) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const Text('등불 엽서',
                          style: TextStyle(fontFamily: 'Jua', fontSize: 30, color: cream), textAlign: TextAlign.center),
                      const SizedBox(height: 4),
                      const Text('마음이 닿을 말을 골라 띄워 보세요.',
                          style: TextStyle(fontSize: 15, color: soft), textAlign: TextAlign.center),
                      const SizedBox(height: 14),
                      Center(
                        child: SizedBox(
                          height: (box.maxHeight * .4).clamp(220, 460).toDouble(),
                          child: AspectRatio(
                            aspectRatio: cardSize.width / cardSize.height,
                            child: Semantics(
                              image: true,
                              label: '밤 강에 등불을 실은 종이배가 떠 있는 엽서',
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: _ready
                                    ? RepaintBoundary(child: CustomPaint(painter: _CardPainter(_art, cardPhrases[_picked])))
                                    : const ColoredBox(color: launchNavy),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      for (var i = 0; i < cardPhrases.length; i++) _choice(i),
                    ]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    // 안내가 나올 때 위의 문구가 밀리지 않게 한 줄 자리를 늘 비워 둡니다.
                    Semantics(
                      liveRegion: true,
                      child: Text(_note, style: const TextStyle(fontSize: 15, color: cream), textAlign: TextAlign.center),
                    ),
                    const SizedBox(height: 6),
                    FilledButton(
                      key: _sendKey,
                      onPressed: _ready && !_busy ? _send : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFFB74A),
                        foregroundColor: const Color(0xFF2A1A05),
                        disabledBackgroundColor: const Color(0xFF8A7146),
                        disabledForegroundColor: const Color(0xFF2A1A05),
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('엽서 보내기', style: TextStyle(fontFamily: 'Jua', fontSize: 20)),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      style: TextButton.styleFrom(foregroundColor: soft, minimumSize: const Size.fromHeight(44)),
                      child: const Text('돌아가기', style: TextStyle(fontSize: 15)),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _choice(int i) {
    final on = i == _picked;
    final text = cardPhrases[i].replaceAll('\n', ' ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: on,
        label: text,
        excludeSemantics: true,
        child: Material(
          color: on ? const Color(0x33FFE2A8) : const Color(0x0DFFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: on ? const Color(0xFFFFE2A8) : const Color(0x00000000), width: 1.4),
          ),
          child: InkWell(
            onTap: _busy
                ? null
                : () => setState(() {
                      _picked = i;
                      _note = '';
                    }),
            customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              alignment: Alignment.centerLeft,
              child: Text(text, style: TextStyle(fontSize: 16, color: on ? const Color(0xFFFFF1D2) : const Color(0xFFB9CEDA))),
            ),
          ),
        ),
      ),
    );
  }
}
