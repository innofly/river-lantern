// 강변 우체국: 강가 사람들이 보낸 편지와 답장.
//
// 편지마다 여러 판에 걸쳐 채우는 목표가 있고, 진행도는 판이 끝나도 남습니다(세 난이도 공유).
// 다 채우면 강가에 변화가 생기고, 다음 출발 때 답장과 장식을 받습니다. 지금은 첫 편지 한 통입니다.

class LetterSpec {
  const LetterSpec({
    required this.title,
    required this.from,
    required this.body,
    required this.goal,
    required this.howTo,
    required this.reply,
    required this.reward,
    required this.rewardNote,
  });

  final String title;
  final String from;
  final String body;

  /// 모아야 하는 등불 수.
  final int goal;
  final String howTo;
  final String reply;

  /// 답장과 함께 받는 장식 이름과 설명.
  final String reward;
  final String rewardNote;
}

const firstLetter = LetterSpec(
  title: '별이 달린 창문',
  from: '갈대밭 끝집 아이',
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
);

/// 별 창문 집이 서 있는 거리(m). 매 판 같은 자리에 있어서, 다음 판에 다시 찾아볼 수 있습니다.
/// 보통 난이도에서 출발 후 약 10초 뒤에 지나갑니다.
const houseMeters = 45.0;

/// 장식 이름. 저장 값으로도 씁니다.
const decoStar = 'star';
