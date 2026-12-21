// 화면 테마 3개: 달빛 수채화, 한지 공예, 가을 축제.
// 그림 파일 이름, 그리는 크기, 색을 한곳에 모았습니다. 그림은 art.dart가 읽고 scene.dart가 그립니다.
import 'dart:ui';

import 'progress.dart' show boatTiers;

enum ThemeId { moonlight, hanji, festival }

/// 강둑에 따로 놓는 장식(버드나무, 연꽃, 한옥 등).
class PropSpec {
  const PropSpec(this.name, {required this.width, required this.over, this.weight = 1, this.sway = 0, this.hang = false});

  /// 그림 파일 이름(확장자 제외).
  final String name;

  /// 그리는 폭(논리 px). 높이는 그림 비율대로.
  final double width;

  /// 강 쪽으로 내미는 폭(px). 나머지는 강둑 위에 놓입니다. 배와 장애물을 가리지 않도록 작게 둡니다.
  final double over;

  /// 나오는 비율.
  final int weight;

  /// 바람에 흔들리는 최대 각도(라디안).
  final double sway;

  /// 위에 매달려 늘어지는 모양(버드나무 가지). 흔들리는 중심이 그림 위쪽입니다.
  final bool hang;
}

class RiverTheme {
  const RiverTheme({
    required this.id,
    required this.bankFill,
    required this.glint,
    required this.insetL,
    required this.insetR,
    required this.props,
    required this.whirl,
    required this.stone,
    this.extras = const [],
  });

  final ThemeId id;
  String get folder => id.name;

  /// 강둑 띠 바깥쪽(화면 가장자리)을 채우는 색.
  final Color bankFill;

  /// 수면에 가로로 반짝이는 빛줄기 색.
  final Color glint;

  /// 강둑 띠에서 실제 강둑 경계에 맞출 위치(원본 그림 px, 화면 가장자리 쪽부터).
  /// 그림이 절반 이상 채워진 곳까지입니다. 그 바깥의 성긴 풀잎만 물 위로 살짝 나옵니다.
  final double insetL, insetR;

  final List<PropSpec> props;

  /// 소용돌이 물결 색.
  final Color whirl;

  /// 다리 기둥과 상판 돌 색(밝은 면).
  final Color stone;

  /// 테마에만 있는 그림(달빛 반사와 편지 그림, 종이 물결, 붉은 다리).
  final List<String> extras;
}

/// 강둑 띠 그림을 그릴 때의 배율(논리 px / 원본 px). 에셋 미리보기(폭 390)와 같은 크기입니다.
const bankArtScale = .39;

const themes = <RiverTheme>[
  RiverTheme(
    id: ThemeId.moonlight,
    bankFill: Color(0xFF0C1A1C),
    glint: Color(0xFFBFD8EE),
    insetL: 29,
    insetR: 32,
    whirl: Color(0xFFC8E8FF),
    stone: Color(0xFF6B7684),
    props: [
      PropSpec('willow', width: 104, over: 30, weight: 2, sway: .035, hang: true),
      PropSpec('reeds', width: 54, over: 10, weight: 3, sway: .05),
      PropSpec('lotus', width: 58, over: 26, weight: 2),
    ],
    extras: ['moon_reflection', ...letterImages],
  ),
  RiverTheme(
    id: ThemeId.hanji,
    bankFill: Color(0xFF0B2724),
    glint: Color(0xFF9FD8C8),
    insetL: 49,
    insetR: 63,
    whirl: Color(0xFFE7C77A),
    stone: Color(0xFF5F7A78),
    props: [
      PropSpec('lily_pads', width: 56, over: 28, weight: 3),
      PropSpec('lotus_coral', width: 40, over: 22, weight: 2),
      PropSpec('lotus_peach', width: 40, over: 22, weight: 2),
    ],
    extras: ['paper_ripple'],
  ),
  RiverTheme(
    id: ThemeId.festival,
    bankFill: Color(0xFF181020),
    glint: Color(0xFFB9A8F0),
    insetL: 52,
    insetR: 75,
    whirl: Color(0xFFD8C2FF),
    stone: Color(0xFF8A3A2E),
    props: [
      PropSpec('hanok', width: 92, over: 8, weight: 2),
      PropSpec('maple', width: 80, over: 24, weight: 3, sway: .03, hang: true),
      PropSpec('persimmon', width: 70, over: 18, weight: 2, sway: .03, hang: true),
      PropSpec('stone_lamp', width: 30, over: 2, weight: 2),
    ],
    extras: ['bridge'],
  ),
];

/// 첫 편지(별이 달린 창문) 그림. 별 창문 집은 늘 달빛 구간(45m)에 있어 달빛 테마에만 있습니다.
const letterImages = ['house_off', 'house_on', 'star', 'letter_paper'];

/// 테마마다 공통으로 있는 그림.
const themedImages = [
  'water', 'bank_left', 'bank_right', 'boat', 'lantern', 'rock', 'log',
  'hud', 'button', 'lives_panel', 'combo_panel',
];

/// 세 테마가 함께 쓰는 그림.
const commonImages = [
  'fx/glow', 'fx/reflection', 'fx/wake', 'fx/ripple', 'fx/foam', 'fx/firefly',
  'ui/life_on', 'ui/life_off', 'ui/timer_fill', 'ui/timer_track',
  'ui/sound_on', 'ui/sound_off', 'ui/pause', 'ui/resume',
];

const artRoot = 'assets/images/river_lantern';

/// 레벨별 배의 세 층. 이 순서(뒤에서 앞으로)로 그립니다.
const boatLayers = ['glow', 'wake', 'boat'];

/// 레벨별 배 그림 경로. [tier]는 boatTiers 안의 순서입니다.
String boatPath(RiverTheme t, int tier, String layer) => '$artRoot/boats/${t.folder}/${boatTiers[tier].file}_$layer.webp';

/// 레벨별 배 그림 전체 경로. 시작할 때 모두 읽지 않고, 쓰는 단계만 그때그때 읽습니다(Art.boats).
List<String> allBoatPaths() => [
      for (final t in themes)
        for (var i = 0; i < boatTiers.length; i++)
          for (final l in boatLayers) boatPath(t, i, l),
    ];

/// 앱에 넣는 모든 그림 경로.
List<String> allArtPaths() => [
      for (final t in themes) ...[
        for (final n in themedImages) '$artRoot/${t.folder}/$n.webp',
        for (final p in t.props) '$artRoot/${t.folder}/${p.name}.webp',
        for (final e in t.extras) '$artRoot/${t.folder}/$e.webp',
      ],
      for (final n in commonImages) '$artRoot/common/$n.webp',
    ];
