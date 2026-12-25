/// 개인정보 처리방침. 앱 안의 화면과 스토어에 올릴 웹 페이지(docs/privacy.html)가 이 글을 함께 씁니다.
/// 고친 뒤에는 `dart run tool/make_privacy.dart`로 웹 페이지를 다시 만듭니다.
///
/// 앱이 하는 일이 바뀌면(서버, 광고, 분석 도구, 새 권한) 이 글부터 고쳐야 합니다.
library;

const privacyTitle = '개인정보 처리방침';
const privacyDate = '2026년 12월 25일부터 적용';
const privacyIntro = '강물 등불은 개인정보를 모으지 않습니다. 회원 가입, 광고, 이용 분석 도구가 없고, 게임 기록을 보내는 서버도 없습니다.';

/// (제목, 내용)
const List<(String, String)> privacySections = [
  (
    '폰에만 저장하는 것',
    '최고 점수, 레벨, 모은 등불 수, 편지 진행, 배 장식 같은 게임 기록과 소리, 진동 설정을 폰 안에 저장합니다. 이어서 플레이하는 데만 쓰고, 개발자는 볼 수 없습니다. '
        '앱을 지우면 함께 지워집니다. 폰의 백업을 켜 두셨다면 Apple이나 Google 계정의 백업에 들어갈 수 있으며, 이는 폰의 백업 설정에서 끌 수 있습니다.',
  ),
  (
    '등불 엽서를 보낼 때',
    '보내기를 누를 때만 폰의 공유 창이 열리고, 직접 고른 앱으로 엽서 그림 한 장이 전달됩니다. 엽서에는 고른 문구와 게임 그림만 있습니다. '
        '누구에게 보냈는지 앱은 저장하지 않습니다. 마지막 엽서 그림은 폰의 임시 파일로 남았다가 다음 엽서로 바뀌거나 폰이 정리합니다. 보낸 뒤의 처리는 고른 앱의 방침을 따릅니다. 사진에 저장을 고르면 폰이 사진 추가 권한을 물을 수 있습니다.',
  ),
  (
    '다른 곳에 주는 것',
    '모으는 정보가 없으므로 다른 회사나 사람에게 주거나 처리를 맡기는 정보도 없습니다.',
  ),
  (
    '어린이',
    '나이와 관계없이 누구의 개인정보도 모으지 않습니다.',
  ),
  (
    '내용이 바뀔 때',
    '앱에 새 기능이 생겨 이 내용이 달라지면, 그 기능이 나오기 전에 이 글을 먼저 고칩니다.',
  ),
  (
    '문의',
    'App Store 또는 Google Play의 강물 등불 페이지에 적힌 개발자 연락처로 보내 주세요.',
  ),
];

/// 스토어의 개인정보 처리방침 주소에 올릴 웹 페이지.
String privacyHtml() => '''
<!DOCTYPE html>
<html lang="ko">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>강물 등불 $privacyTitle</title>
<style>
body{margin:0;background:#02122a;color:#d8e3ea;font:16px/1.75 system-ui,"Apple SD Gothic Neo","Malgun Gothic",sans-serif;word-break:keep-all;overflow-wrap:anywhere}
main{max-width:640px;margin:0 auto;padding:40px 20px 64px}
h1{color:#ffe2a8;font-size:26px;line-height:1.35;margin:0 0 4px}
h2{color:#ffe2a8;font-size:18px;margin:32px 0 6px}
p{margin:0}
.date{color:#9db3c1;font-size:14px;margin-bottom:24px}
</style>
</head>
<body>
<main>
<h1>강물 등불 $privacyTitle</h1>
<p class="date">$privacyDate</p>
<p>$privacyIntro</p>
${[for (final (t, b) in privacySections) '<h2>$t</h2>\n<p>$b</p>'].join('\n')}
</main>
</body>
</html>
''';
