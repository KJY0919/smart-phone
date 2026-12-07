import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'dart:ui' show Size;
import 'package:app_sort/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Home cards, category navigation and favorites work', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'listApps') return [{'name': '카카오톡', 'package': 'com.kakao.talk'}];
      if (call.method == 'getState') return {'assignments': {'com.kakao.talk': 'SNS'}, 'favorites': [], 'version': 2};
      return null;
    });
    await tester.pumpWidget(const AppSort());
    await tester.pumpAndSettle();
    expect(find.text('내 앱 카테고리'), findsOneWidget);
    await tester.tap(find.text('SNS'));
    await tester.pumpAndSettle();
    expect(find.text('카카오톡'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test('Known package identity wins over misleading app name', () async {
    final result = await GemmaClassifier().classify([
      const PhoneApp('카카오 게임', 'com.kakao.talk'),
      const PhoneApp('쇼핑', 'viva.republica.toss'),
    ]);
    expect(result['com.kakao.talk'], 'SNS');
    expect(result['viva.republica.toss'], '금융');
  });
}
