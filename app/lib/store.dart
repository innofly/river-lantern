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

  /// 편지 진행도. [i]는 letters.dart의 letters 안 순서(0 = 첫 편지)이고, 키는 river-lantern-letter{i+1}입니다.
  /// 첫 편지는 모은 등불 수, 두 번째 편지는 찾은 풍경 소리 수,
  /// 세 번째 편지는 다리에 등을 걸었는지(0, 1)입니다. 다 모으면 목표 수에서 멈춥니다.
  int letterProgress(int i) => _p.getInt('river-lantern-letter${i + 1}') ?? 0;
  void setLetterProgress(int i, int v) => _p.setInt('river-lantern-letter${i + 1}', v);

  /// 편지 [i]의 답장을 읽었는지. 답장은 한 번만 옵니다.
  bool letterReplySeen(int i) => _p.getBool('river-lantern-letter${i + 1}-reply') ?? false;
  void setLetterReplySeen(int i, bool v) => _p.setBool('river-lantern-letter${i + 1}-reply', v);

  /// 기본 항해에서 닿아 본 가장 먼 구간(0 달빛 갈대밭, 1 연꽃 못, 2 가을 축제). '편지 연습'을 여는 기준입니다.
  int get reached => _p.getInt('river-lantern-reached') ?? 0;
  set reached(int v) => _p.setInt('river-lantern-reached', v);

  /// 지금까지 모은 등불 수(모든 판의 합). 강가가 자라는 기준으로 쓸 값입니다.
  int get lanterns => _p.getInt('river-lantern-lanterns') ?? 0;
  set lanterns(int v) => _p.setInt('river-lantern-lanterns', v);

  /// 불을 켜 본 나루의 단계(0 없음, 1 등불길). 단계가 오른 뒤 첫 판에만 켜지는 장면을 보여 줍니다.
  int get dock => _p.getInt('river-lantern-dock') ?? 0;
  set dock(int v) => _p.setInt('river-lantern-dock', v);

  /// 후일담 편지의 상태(dock.dart의 newsNone, newsArrived, newsRead, newsMet).
  int get news => _p.getInt('river-lantern-news') ?? 0;
  set news(int v) => _p.setInt('river-lantern-news', v);

  /// 첫 실행 튜토리얼을 마쳤거나 건너뛰었는지.
  bool get tutorialDone => _p.getBool('river-lantern-tutorial') ?? false;
  set tutorialDone(bool v) => _p.setBool('river-lantern-tutorial', v);

  /// 앱을 켤 때 튜토리얼부터 시작할지. 튜토리얼이 생기기 전부터 하던 사람에게는 나오지 않습니다.
  bool get needsTutorial =>
      !tutorialDone && xp == 0 && letterProgress(0) == 0 && !['easy', 'normal', 'hard'].any((d) => best(d) > 0);

  /// 세 번째 편지: 모은 다리 그림(비트 합. 1 달, 2 토끼)과 지금 다리에 건 그림(0 없음, 1 달, 2 토끼).
  int get lampArts => _p.getInt('river-lantern-lamps') ?? 0;
  set lampArts(int v) => _p.setInt('river-lantern-lamps', v);
  int get lamp => _p.getInt('river-lantern-lamp') ?? 0;
  set lamp(int v) => _p.setInt('river-lantern-lamp', v);

  /// 첫 편지의 진행도와 답장(이전 이름. 키는 같습니다).
  int get letterStars => letterProgress(0);
  set letterStars(int v) => setLetterProgress(0, v);
  bool get replySeen => letterReplySeen(0);
  set replySeen(bool v) => setLetterReplySeen(0, v);

  /// 배에 단 장식. 빈 문자열이면 장식 없음.
  String get deco => _p.getString('river-lantern-deco') ?? '';
  set deco(String v) => _p.setString('river-lantern-deco', v);

  /// 배경음, 효과음, 진동을 켰는지. 소리 설정이 나뉘기 전에 소리를 꺼 둔 사람은 배경음과 효과음이 꺼진 채로 시작합니다.
  bool get music => _p.getBool('river-lantern-music') ?? !_oldMute;
  set music(bool v) => _p.setBool('river-lantern-music', v);
  bool get effects => _p.getBool('river-lantern-effects') ?? !_oldMute;
  set effects(bool v) => _p.setBool('river-lantern-effects', v);
  /// 강에서 줍는 것(items.dart의 PickupKind 순서)을 한 번이라도 주워 봤는지. 처음에만 이름을 보여 주는 데 씁니다.
  bool picked(int kind) => (_p.getInt('river-lantern-picked') ?? 0) & (1 << kind) != 0;
  void markPicked(int kind) {
    if (!picked(kind)) _p.setInt('river-lantern-picked', (_p.getInt('river-lantern-picked') ?? 0) | 1 << kind);
  }

  /// 스피커 버튼으로 모두 끄기 전의 (배경음, 효과음). 앱을 다시 켜도 버튼을 누르면 이대로 돌아옵니다.
  (bool, bool) get soundBefore {
    final v = _p.getInt('river-lantern-sound-before') ?? 3;
    return (v & 1 != 0, v & 2 != 0);
  }

  set soundBefore((bool, bool) v) => _p.setInt('river-lantern-sound-before', (v.$1 ? 1 : 0) | (v.$2 ? 2 : 0));
  bool get haptics => _p.getBool('river-lantern-haptics') ?? true;
  set haptics(bool v) => _p.setBool('river-lantern-haptics', v);
  bool get _oldMute => _p.getBool('$_key-mute') ?? false;
}
