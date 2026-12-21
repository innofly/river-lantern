import 'package:shared_preferences/shared_preferences.dart';

/// 최고 기록과 설정을 폰 안에 저장합니다.
///
/// 키 이름은 웹 버전(index.html)과 같지만 기록이 공유되지는 않습니다. 웹 버전은 브라우저 저장소를 쓰고,
/// 앱은 SharedPreferences가 키 앞에 `flutter.`를 붙여 따로 저장합니다.
class Store {
  Store(this._p);

  static Future<Store> open() async => Store(await SharedPreferences.getInstance());

  final SharedPreferences _p;
  static const _key = 'river-lantern-best';

  String _bestKey(String diff) => diff == 'normal' ? _key : '$_key-$diff';

  int best(String diff) => _p.getInt(_bestKey(diff)) ?? 0;
  void setBest(String diff, int v) => _p.setInt(_bestKey(diff), v);

  String get diff => _p.getString('$_key-diff') ?? 'normal';
  set diff(String v) => _p.setString('$_key-diff', v);

  /// 지금까지 모은 경험치(레벨은 이 값에서 계산합니다. progress.dart).
  /// 웹 버전에는 없는 값이라 다른 키와 달리 'river-lantern-best-' 아래에 두지 않습니다.
  int get xp => _p.getInt(_xpKey) ?? 0;
  set xp(int v) => _p.setInt(_xpKey, v);
  static const _xpKey = 'river-lantern-xp';

  bool get muted => _p.getBool('$_key-mute') ?? false;
  set muted(bool v) => _p.setBool('$_key-mute', v);
}
