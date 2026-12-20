# 강물 등불 (Flutter 앱)

웹 버전(저장소 루트의 `index.html`)을 Flutter + [Flame](https://flame-engine.org/)으로 옮긴 앱입니다. 게임 규칙, 수치, 그림, 효과음은 웹 버전과 같습니다.

## 실행

```bash
flutter pub get
flutter run            # 연결된 기기나 시뮬레이터에서 실행
flutter test           # 게임 규칙 테스트
```

웹으로 확인하려면 `flutter build web --no-web-resources-cdn` 후 `build/web`을 아무 정적 서버로 띄우면 됩니다.

iOS 빌드는 Mac과 Xcode가 필요합니다.

## 코드 구성

| 파일 | 내용 |
|---|---|
| `lib/main.dart` | 화면 구성: 점수판, 남은 배, 메뉴, 일시정지, 게임 오버, 키보드 조작 |
| `lib/game.dart` | 게임 진행: 난이도 수치, 장애물·등불 생성, 충돌, 점수, 목숨 |
| `lib/paint.dart` | 그림: 강물, 바위, 통나무, 등불, 종이배, 강둑과 갈대 |
| `lib/sound.dart` | 효과음과 강물 배경음 |
| `lib/store.dart` | 최고 기록과 설정 저장 (웹 버전과 같은 키 이름) |
| `tool/make_sounds.py` | 효과음 WAV 파일 생성 스크립트 |
| `test/widget_test.dart` | 저장, 진행, 게임 오버 테스트 |

## 웹 버전과 달라진 점

- **햅틱:** 등불을 모을 때, 부딪힐 때, 게임이 끝날 때 진동이 울립니다 (`HapticFeedback`).
- **자동 일시정지:** 앱이 백그라운드로 가거나 전화가 오면 멈춥니다.
- **효과음:** 코드로 합성하던 소리를 같은 소리의 WAV 파일로 바꿨습니다. 소리를 바꾸려면 `tool/make_sounds.py`를 고친 뒤 `python3 tool/make_sounds.py`를 실행합니다.
- **폰트:** Jua, Gowun Dodum을 앱에 넣었습니다 (SIL Open Font License, `assets/fonts/OFL-*.txt`).

## 출시 전에 정할 것

- **앱 식별자:** 지금은 iOS `com.innofly.riverLantern`, Android `com.innofly.river_lantern`입니다. 스토어에 한 번 올리면 바꿀 수 없으니 출시 전에 확정해야 합니다.
- **폰트 용량:** 두 폰트가 합쳐 약 9MB입니다. 쓰는 글자만 남기는 서브셋으로 줄일 수 있습니다.
- **앱 아이콘과 시작 화면:** 아직 Flutter 기본값입니다.
