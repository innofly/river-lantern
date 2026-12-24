import 'dart:async';

import 'package:flutter/services.dart';

/// 진동. 아이폰과 안드로이드의 가벼운 촉각 반응만 쓰고, 설정에서 끌 수 있습니다.
/// 진동 장치가 없는 기기와 웹에서는 아무 일도 하지 않습니다.
abstract final class Haptics {
  /// 저장된 설정을 읽은 뒤 바뀝니다(main.dart).
  static bool on = true;

  /// 등불을 모을 때, 버튼: 겨우 느껴지는 세기.
  static void tick() => _do(HapticFeedback.selectionClick);

  /// 아슬아슬, 연속 배율, 별과 등이 켜질 때.
  static void light() => _do(HapticFeedback.lightImpact);

  /// 부딪혔을 때.
  static void medium() => _do(HapticFeedback.mediumImpact);

  /// 판이 끝났을 때.
  static void heavy() => _do(HapticFeedback.heavyImpact);

  static void _do(Future<void> Function() f) {
    if (on) unawaited(f().catchError((_) {}));
  }
}
