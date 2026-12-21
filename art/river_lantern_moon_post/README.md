# 달빛 테마 · 별이 달린 창문

[조립 예시](preview/moonlight.png) · [파일별 크기와 배치 정보](docs/manifest.json) · [제작 프롬프트](docs/prompts.md)

기존 달빛 테마에 추가하는 투명 PNG 4장이다. ZIP의 `assets/images/river_lantern/moonlight/` 안에 있는 네 파일을 게임의 `app/assets/images/river_lantern/moonlight/`에 추가한다. 기존 테마 파일은 유지한다. 해당 폴더가 이미 Flutter의 `assets` 목록에 있으면 경로를 다시 등록할 필요가 없다.

| 파일 | 크기 | 용도 |
|---|---:|---|
| [house_off.png](assets/images/river_lantern/moonlight/house_off.png) | 1299 × 1211 | 불이 꺼진 집 |
| [house_on.png](assets/images/river_lantern/moonlight/house_on.png) | 1299 × 1211 | 창문에 별이 켜진 집 |
| [letter_paper.png](assets/images/river_lantern/moonlight/letter_paper.png) | 1122 × 1402 | 제목과 본문을 자유롭게 얹는 빈 편지지 |
| [star.png](assets/images/river_lantern/moonlight/star.png) | 1254 × 1254 | 배에서 창문으로 이동하거나 편지 머리에 얹는 별 장식 |

## 창문에 별을 켤 때

1. 집 두 상태에 같은 위치, 크기와 기준점을 쓴다. 두 이미지의 알파값은 픽셀 단위로 동일하다.
2. 원본 왼쪽 위를 기준으로 창문 중심은 `(643, 768)`이다. 이동하는 별 PNG는 중심 `(643, 762.5)`, 폭 `306`에 도착하면 켜진 집과 일치한다. 별 상단과 하단의 투명 여백 차이를 반영한 값이다. 화면에는 집의 표시 폭을 1299로 나눈 배율을 적용한다.
3. 별이 도착하면 이동 중인 별을 숨기고 `house_on.png`로 전환한다. 켜진 집에 별이 들어 있다. 두 차례 깜박일 때도 같은 자리에서 두 상태를 교체한다.

## 편지를 띄울 때

미리보기의 글자와 편지 위쪽 별은 별도 레이어다. 권장 본문 영역은 왼쪽 12%, 위 12%, 오른쪽 88%, 아래 76% 좌표 안쪽이다. 하단의 종이배와 연꽃 그림을 피하고 기본 화면 비율을 유지한다. 미리보기는 제목에 Jua, 본문에 Gowun Dodum과 글자색 `#243549`를 사용했다.

Flutter 엔진으로 원화와 조명을 조립하고 PNG 4개를 다시 로드해 확인했다. 이 팩은 정지 PNG이며 앱 변경이나 이동 애니메이션 구현은 포함하지 않는다.

> 저장소 메모: 폰트 라이선스 파일(OFL)은 `app/assets/fonts/`에 이미 있어 이 폴더에서는 뺐다. 앱용 그림은 `app/tool/prepare_art.py`가 만든다.
