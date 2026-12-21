# 강물 등불 게임 에셋

[세 테마 비교](preview/compare.png) · [달빛 수채화](preview/moonlight.png) · [한지 공예](preview/hanji.png) · [가을 축제](preview/festival.png)

세 시안을 바탕으로 개별 PNG 75개를 만들었다. 수면 배경 3개는 불투명하고 나머지 72개는 투명 영역이 있다. 시안에서 서로 겹친 부분은 다시 그려서 원본과 세부 모양이 다를 수 있다. 강둑에는 기본 장식이 포함된다. 버들가지, 연꽃, 한옥 등은 별도로 배치할 수 있는 변형도 제공한다.

## 파일 찾기

기준 경로는 `assets/images/river_lantern/`이다. [전체 목록](docs/manifest.json)에서 각 PNG의 경로, 가로·세로 픽셀, 투명 영역 유무와 바이트 수를 확인할 수 있다.

| 폴더 | 개수 | 용도 |
|---|---:|---|
| `moonlight/` | 15 | 달빛 수채화. 버들가지, 갈대, 연꽃, 달빛 반사 포함 |
| `hanji/` | 15 | 한지 공예. 연꽃 두 색, 연잎, 종이 물결 포함 |
| `festival/` | 16 | 가을 축제. 단풍, 감나무, 한옥, 석등, 붉은 다리 포함 |
| `common/fx/` | 6 | 뱃자국, 등불 반사, 포말, 잔물결, 빛 번짐, 반딧불 |
| `common/ui/` | 12 | 제목과 한글 표기, 음향·재생 버튼 아이콘, 목숨, 시간 막대 |
| `common/digits/` | 11 | 0부터 9까지의 숫자와 곱하기 기호 |

세 테마는 기본 파일명 11개를 공유한다. 아래 표에는 확장자 `.png`를 생략했다.

| 레이어 | 파일 | 미리보기 배치 기준 |
|---|---|---|
| 배경 | `water` | 390 × 780 화면 전체. 반복 타일용 이음새는 검증하지 않았다. |
| 가장자리 | `bank_left`, `bank_right` | 화면 양끝에 맞춘다. 달빛은 좌우 폭 68, 54, 한지는 46, 44, 축제는 61, 66이다. |
| 플레이 | `boat`, `lantern`, `rock`, `log` | 배·등불·바위는 중심 기준 너비 59, 28, 43이다. 통나무는 143 × 30이다. |
| 상단 UI | `hud`, `button`, `lives_panel`, `combo_panel` | 각각 382 × 48, 38 × 38, 101 × 32, 72 × 48이다. |

먼저 수면을 그린 뒤 달빛이나 다리, 강둑, 오브젝트, UI를 차례로 겹친다. `glow`는 등불 뒤에, `reflection`은 등불 아래에, `wake`는 배 뒤에 놓는다. 실제 기기에서는 화면 안전 영역에 맞춰 UI 위치를 조정한다.

점수와 연속 횟수는 패널과 분리했다. 게임의 Jua 글꼴로 표시하거나 흰색 숫자 PNG를 색칠해 쓸 수 있다. 미리보기의 점수는 `#FFBD4B`, 최고 기록은 `#FFECC7`이다. `timer_track` 위에 `timer_fill`의 왼쪽을 맞추고 남은 시간에 따라 너비를 바꾼다.

## Flutter와 Flame에서 사용하기

1. 패키지 안의 `assets/images/river_lantern/` 폴더를 게임의 `app/assets/images/river_lantern/`에 복사한다.
2. `app/pubspec.yaml`의 기존 `flutter.assets` 목록에 필요한 폴더만 추가한다. 아래는 세 테마와 공통 파일을 모두 쓰는 예시다. 기존 오디오와 글꼴 설정은 유지한다.

```yaml
flutter:
  assets:
    - assets/audio/
    - assets/images/river_lantern/moonlight/
    - assets/images/river_lantern/hanji/
    - assets/images/river_lantern/festival/
    - assets/images/river_lantern/common/fx/
    - assets/images/river_lantern/common/ui/
    - assets/images/river_lantern/common/digits/
```

3. Flame의 기본 이미지 경로를 쓰는 게임 클래스에서는 `await images.load('river_lantern/moonlight/boat.png')`로 달빛 테마의 배를 읽는다. Flutter 위젯에서는 `Image.asset('assets/images/river_lantern/moonlight/boat.png')`를 쓴다.

미리보기는 Flutter 엔진으로 파일을 다시 읽어 조립한 예시다. 원본 앱에 적용하거나 플레이 테스트를 진행하지 않았다. 실제 게임에서 충돌 범위와 그리기 크기를 따로 맞춰야 한다.

## 제작 자료

- [내장 이미지 생성 도구에 사용한 프롬프트 14개](docs/prompts.md)
- 글꼴은 The Jua Project Authors의 Jua를 사용했다. [SIL Open Font License](docs/OFL-Jua.txt)
- 음향·재생 아이콘은 Flutter에 포함된 Google Material Icons의 `volume_up_rounded`, `volume_off_rounded`, `pause_rounded`, `play_arrow_rounded`를 크림색 PNG로 렌더링했다. [동봉된 라이선스](docs/materialicons_license.txt)
