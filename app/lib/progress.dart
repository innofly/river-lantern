// 레벨과 경험치, 레벨마다 얻는 종이배.
//
// 한 판의 점수가 그대로 경험치가 되고, 경험치가 쌓이면 레벨이 오릅니다(최대 100).
// 레벨 1, 5, 10, 20, 30, 50, 70, 100에 새 배를 얻고, 그 사이 레벨은 지금 레벨 이하에서 가장 높은 배를 씁니다.
// 숫자를 바꾸려면 이 파일만 고치면 됩니다. 저장되는 값은 누적 경험치 하나라, 규칙을 바꿔도 기록이 망가지지 않습니다.

import 'package:flutter/foundation.dart' show kReleaseMode;

import 'dart:math' as math;

class BoatTier {
  const BoatTier(this.level, this.name);

  /// 이 배를 얻는 레벨.
  final int level;
  final String name;

  /// 그림 파일 이름 앞부분. 예: lv020
  String get file => 'lv${level.toString().padLeft(3, '0')}';
}

const boatTiers = [
  BoatTier(1, '첫 항해'),
  BoatTier(5, '촛불배'),
  BoatTier(10, '꽃잎배'),
  BoatTier(20, '달빛배'),
  BoatTier(30, '연꽃배'),
  BoatTier(50, '황금배'),
  BoatTier(70, '별빛배'),
  BoatTier(100, '천상의 배'),
];

const maxLevel = 100;

/// 레벨 [level]에서 다음 레벨로 오르는 데 드는 경험치. 200에서 시작해 레벨마다 30씩 늘어납니다.
///
/// 누적 경험치: Lv.5 980 · Lv.10 2,880 · Lv.20 8,930 · Lv.30 17,980 · Lv.50 45,080 · Lv.70 83,490 · Lv.100 165,330.
/// 1,000점짜리 판으로 치면 Lv.5는 한 판, Lv.20은 9판, Lv.100은 약 165판입니다.
int xpToNext(int level) => 200 + 30 * (level - 1);

/// 레벨 [level]이 되는 데 필요한 누적 경험치.
int xpForLevel(int level) {
  final n = math.max(0, math.min(level, maxLevel) - 1);
  return 200 * n + 15 * n * (n - 1);
}

int levelForXp(int xp) {
  var lo = 1, hi = maxLevel;
  while (lo < hi) {
    final mid = (lo + hi + 1) ~/ 2;
    if (xp >= xpForLevel(mid)) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  return lo;
}

/// 지금 레벨 안에서 다음 레벨까지 채운 비율(0~1). 최고 레벨이면 1.
double levelProgress(int xp) {
  final l = levelForXp(xp);
  if (l >= maxLevel) return 1;
  return ((xp - xpForLevel(l)) / xpToNext(l)).clamp(0.0, 1.0);
}

/// [level]에서 쓰는 배의 순서(boatTiers 안의 위치).
int tierForLevel(int level) => boatTiers.lastIndexWhere((t) => t.level <= level);

/// [level] 다음에 얻을 배. 이미 마지막 배면 null.
BoatTier? nextTier(int level) {
  for (final t in boatTiers) {
    if (t.level > level) return t;
  }
  return null;
}

/// 개발용(출시 빌드에서는 듣지 않음): --dart-define=LEVEL=50 이면 저장된 경험치가 그보다 적을 때 레벨 50부터 보여 줍니다.
const debugLevel = kReleaseMode ? 0 : int.fromEnvironment('LEVEL');

/// 저장된 경험치에 개발용 옵션을 반영한 값.
int effectiveXp(int saved) => debugLevel > 0 ? math.max(saved, xpForLevel(debugLevel)) : saved;

/// 한 판이 끝난 뒤의 경험치 결과.
class RunReward {
  const RunReward({required this.xpBefore, required this.gain});

  final int xpBefore;
  final int gain;

  int get xpAfter => xpBefore + gain;
  int get levelBefore => levelForXp(xpBefore);
  int get levelAfter => levelForXp(xpAfter);
  bool get leveledUp => levelAfter > levelBefore;

  /// 이번 판에 새로 얻은 배. 없으면 null. 한 번에 여러 단계를 넘으면 가장 높은 배.
  BoatTier? get newBoat {
    final a = tierForLevel(levelBefore), b = tierForLevel(levelAfter);
    return b > a ? boatTiers[b] : null;
  }
}
