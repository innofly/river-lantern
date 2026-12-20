import 'package:shared_preferences/shared_preferences.dart';

/// 최고 기록과 설정 저장. 키 이름은 웹 버전(index.html)과 같습니다.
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

  bool get muted => _p.getBool('$_key-mute') ?? false;
  set muted(bool v) => _p.setBool('$_key-mute', v);
}
