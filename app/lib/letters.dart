// 강변 우체국: 강가 사람들이 보낸 편지와 답장.
//
// 편지마다 여러 판에 걸쳐 채우는 목표가 있고, 진행도는 판이 끝나도 남습니다(세 난이도 공유).
// 다 채우면 강가에 변화가 생기고, 다음 출발 때 답장과 장식을 받습니다.
// 편지는 차례로 옵니다. 앞 편지의 답장을 읽으면 다음 편지가 옵니다(한 번에 한 통).

class LetterSpec {
  const LetterSpec({
    required this.title,
    required this.from,
    required this.to,
    required this.body,
    required this.goal,
    required this.howTo,
    required this.reply,
    required this.reward,
    required this.rewardNote,
    required this.deco,
    required this.unit,
    required this.need,
    required this.doneText,
    required this.doneNote,
    required this.go,
  });

  final String title;
  final String from;

  /// 받는 사람 호칭(편지 첫머리).
  final String to;
  final String body;

  /// 모아야 하는 등불 수.
  final int goal;
  final String howTo;
  final String reply;

  /// 답장과 함께 받는 장식 이름과 설명.
  final String reward;
  final String rewardNote;

  /// 답장과 함께 받는 장식의 저장 값(decoStar 등). 배에 다는 장식이 없는 편지는 빈 문자열입니다.
  final String deco;

  /// 진행도 단위(화면 표시용). 예: '별', '소리'.
  final String unit;

  /// 결과 화면에서 남은 수를 알려 주는 글. {n} 자리에 남은 수가 들어갑니다.
  final String need;

  /// 완성한 판의 결과 화면 글.
  final String doneText;

  /// 메뉴에서 완성한 편지를 다시 볼 때의 한 줄.
  final String doneNote;

  /// 답장 화면의 출발 버튼(장식을 달고 출발).
  final String go;

  String needText(int left) => need.replaceAll('{n}', '$left');
}

const firstLetter = LetterSpec(
  title: '별이 달린 창문',
  from: '갈대밭 끝집 아이',
  to: '뱃사공님께',
  body: '우리 집은 강에서 보면 옆집이랑 똑같아요.\n'
      '엄마가 밤배를 몰고 오실 때 알아보게,\n'
      '창에 별을 하나 달아 주세요.',
  goal: 5,
  howTo: '등불 5개를 모으면 별이 완성돼요. 여러 판에 나눠 모아도 돼요.',
  reply: '별 고마워요!\n'
      '어젯밤엔 엄마가 우리 집 앞에서만 뿌뿌, 두 번 울렸어요.\n'
      '종이 한쪽을 접어 별을 하나 더 만들었어요. 배 돛에 달아 주세요.',
  reward: '별 편지호',
  rewardNote: '돛 한쪽에 손으로 그린 별이 들어가요.',
  deco: decoStar,
  unit: '별',
  need: '창문에 별을 달려면 등불이 {n}개 더 필요해요.',
  doneText: '창가에 별이 켜졌어요',
  doneNote: '창가에 별이 켜졌어요',
  go: '돛에 별을 달고 출발',
);

/// 두 번째 편지. 첫 편지의 답장을 읽으면 옵니다.
/// 연꽃 못 구간에서 방울 달린 등불 세 개(세 음)를 차례로 모으면, 연꽃 못 어귀의 풍경이 다시 울립니다.
const secondLetter = LetterSpec(
  title: '소리를 잃어버린 풍경',
  from: '연꽃 못가 기와집 아이',
  to: '뱃사공님께',
  body: '할아버지가 처마에 달아 주신 풍경이\n'
      '바람이 불어도 조용해요.\n'
      '강에 빠진 소리 세 개를 찾아 주실래요?',
  goal: 3,
  howTo: '연꽃 못(300m)에서 방울 달린 등불 3개를 모아 주세요. 여러 판에 나눠 모아도 돼요.',
  reply: '풍경이 다시 울려요!\n'
      '할아버지는 그 소리를 들으면 창문을 열어 두세요.\n'
      '이제 바람이 언제 집에 오는지 알아요.\n'
      '남은 방울 하나를 배에 달아 드릴게요.',
  reward: '풍경 달린 배',
  rewardNote: '방향을 크게 바꾸면 뱃머리의 작은 방울이 흔들려요.',
  deco: decoBell,
  unit: '소리',
  need: '풍경 소리를 찾으려면 방울 등불이 {n}개 더 필요해요.',
  doneText: '풍경이 소리를 되찾았어요',
  doneNote: '연꽃 못 어귀에서 풍경이 울려요',
  go: '뱃머리에 방울을 달고 출발',
);

/// 세 번째 편지. 두 번째 편지의 답장을 읽으면 옵니다.
/// 가을 축제의 돌다리에서 달 또는 토끼 문양이 뜬 통로를 기둥에 닿지 않고 지나면, 고른 등이 다리에 걸립니다.
/// 답장을 펼친 뒤에는 세 편을 잇는 엽서가 나옵니다.
const thirdLetter = LetterSpec(
  title: '마지막 빈자리',
  from: '가을 축제 등지기',
  to: '뱃사공님께',
  body: '오늘은 강에서 보는 사람도\n'
      '한 명쯤 있겠지요?\n'
      '다리 밑에 등 하나를 비워 뒀어요.\n'
      '달과 토끼 중에 골라 주세요.',
  goal: 1,
  howTo: '가을 축제(650m) 돌다리에서 달이나 토끼 쪽으로, 기둥에 닿지 않고 지나가 주세요.',
  reply: '골라 주신 등을 다리에 걸었어요.\n'
      '강 위에서 올려다본 축제는\n'
      '어떤 모양이었나요?',
  reward: '강가의 엽서',
  rewardNote: '별 켜진 집, 풍경, 축제 다리를 한 장에 담았어요.',
  deco: '',
  unit: '등',
  need: '돌다리를 기둥에 닿지 않고 지나면 빈자리에 등이 걸려요.',
  doneText: '빈자리에 등이 걸렸어요',
  doneNote: '축제 다리에 등이 걸려 있어요',
  go: '엽서 펼쳐 보기',
);

/// 편지 순서. 저장 키(river-lantern-letter1, letter2 …)도 이 순서를 따릅니다.
const letters = [firstLetter, secondLetter, thirdLetter];

/// 별 창문 집이 서 있는 거리(m). 매 판 같은 자리에 있어서, 다음 판에 다시 찾아볼 수 있습니다.
/// 보통 난이도에서 출발 후 약 10초 뒤에 지나갑니다.
const houseMeters = 45.0;

/// 별 창문 집 그림(house_off·house_on, 원본 1299×1211 px)의 좌표.
/// art/river_lantern_moon_post/docs/manifest.json의 값과 같습니다. 두 그림은 알파가 같아 같은 자리에 겹쳐 바꿉니다.
const houseArtW = 1299.0, houseArtH = 1211.0;

/// 창문 중심. 게임의 housePos()가 가리키는 점입니다.
const houseWindowX = 643.0, houseWindowY = 768.0;

/// 날아온 별(star.png, 정사각형)이 이 중심과 폭으로 내려앉으면 켜진 집의 별과 겹칩니다.
const houseStarY = 762.5, houseStarW = 306.0;

/// 화면에 그리는 집 그림 폭(논리 px).
const houseDrawW = 78.0;

/// 장식 이름. 저장 값으로도 씁니다.
const decoStar = 'star';
const decoBell = 'bell';

/// 달과 토끼 그림을 모두 모으면 받는 장식(편지 답장이 아니라 그림 수집 보상).
const decoRabbit = 'rabbit';

/// 메뉴에 보이는 장식 이름.
const decoNames = {decoStar: '별 편지호', decoBell: '풍경 달린 배', decoRabbit: '달토끼배'};

/// 다리에 거는 그림. 값은 저장할 때 쓰는 비트입니다.
const lampMoon = 1, lampRabbit = 2;
const lampNames = {lampMoon: '달', lampRabbit: '토끼'};

/// 가을 축제에 들어서고 이만큼(m) 지나면 첫 돌다리가 나옵니다. 들어설 때의 안내 글을 읽을 시간입니다.
const bridgeMeters = 14.0;

/// 문양이 뜬 돌다리가 다시 나오기까지의 최소 거리(m).
const bridgeGapMeters = 30.0;

/// 편지 연습의 길이(m). 편지의 구간이 시작하는 곳부터 이만큼 가면 끝납니다.
const practiceMeters = 150.0;

/// 풍경이 걸린 처마의 자리: 연꽃 못 구간이 시작하고 이만큼(m) 지난 곳, 오른쪽 강둑.
/// 구간이 다시 돌아올 때마다 그 어귀에 있습니다.
const chimeMeters = 14.0;

/// 방울 등불이 다시 나오기까지의 최소 거리(m). 놓치면 이만큼 간 뒤 같은 음이 다시 나옵니다.
const bellGapMeters = 18.0;
