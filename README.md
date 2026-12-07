# AppSort

## 15주차 제출 자료

- [기획 문서](plan.txt)
- [진행 과정](process.txt)
- [테스트 내용 1 — 즐겨찾기 및 실제 앱 아이콘](Screenshot1.jpg)
- [테스트 내용 2 — 교통·지도 카테고리 필터](Screenshot2.jpg)
- [테스트 내용 3 — 홈 카테고리 및 앱 수](Screenshot3.jpg)

[Android APK 다운로드](https://github.com/KJY0919/smart-phone/raw/refs/heads/main/downloads/AppSort.apk)

홈 화면에서 카테고리 카드를 누르면 해당 앱을 볼 수 있습니다. 하단 메뉴로 전체 앱, 즐겨찾기, 설정을 이동합니다.

분류는 대표 앱의 정확한 패키지명과 Gemma 4의 용도 분석을 함께 사용합니다. 설정의 **전체 앱 다시 분류**로 자동 분류 결과를 갱신할 수 있으며 직접 수정한 분류는 유지됩니다. 이 버전으로 처음 실행하면 이전 자동 분류 결과를 다시 판단합니다.

Android 스마트폰에 설치된 실행 가능한 앱을 Gemma 4로 분류하고, 검색·실행·즐겨찾기·분류 수정을 할 수 있는 Flutter 앱입니다.

## 실행

1. Android Studio 또는 VS Code에서 저장소 루트 폴더를 엽니다.
2. Android SDK와 Flutter SDK를 설치하고 Android 기기에서 개발자 옵션의 USB 디버깅을 켭니다.
3. 터미널에서 `flutter pub get`, `flutter run`을 실행합니다.
4. APK가 필요하면 `flutter build apk --debug`를 실행합니다. 결과는 `build/app/outputs/flutter-apk/app-debug.apk`입니다.

분류 서버는 이 저장소의 기존 과제와 같은 `https://krchoi.com/gemma4/v1`이며 모델은 `gemma4`입니다. 주소를 바꿔야 할 경우 `lib/main.dart`의 `endpoint`를 수정합니다. 인터넷 연결이 필요합니다.

## 동작

- 앱을 열거나 다른 앱에서 돌아오면 설치된 실행 가능 앱을 다시 조회합니다.
- 아직 분류되지 않은 앱의 **이름과 패키지명**을 실습 서버에 전송하고, 서버가 반환한 카테고리를 기기에 저장합니다.
- 서버가 응답하지 않으면 앱은 계속 사용할 수 있습니다. 미분류 앱은 **다시 분류** 버튼으로 재시도합니다.
- 앱을 누르면 실행됩니다. 연필 버튼이나 길게 누르기로 분류를 수정하고, 별표로 즐겨찾기를 저장합니다.
- Android의 다른 홈 화면 폴더를 옮기는 기능은 없습니다. AppSort 안에서 분류해 보여줍니다.

Android 11 이상의 패키지 공개 범위를 고려해 런처에서 실행 가능한 앱만 조회합니다. 시스템 앱과 숨겨진 앱은 표시되지 않을 수 있습니다. Google Play 배포 전에는 앱 조회 정책과 개인정보 안내를 별도로 검토해야 합니다.
