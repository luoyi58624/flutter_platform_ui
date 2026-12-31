import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart';

import 'support/evidence.dart';

void main() {
  Finder button(String text) => find.byWidgetPredicate((w) => w is AndroidButton && w.child == text);
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  Future<GlobalKey> open(WidgetTester tester) async {
    final screen = await Evidence.mount(tester, GalleryApp(initialPage: Exhibit.named('dialog')), const Size(400, 780));
    await tester.tap(button('新建相册'));
    await tester.pumpAndSettle();
    expect(tester.state<InputState>(find.byType(AndroidInput)).focused, isTrue);
    return screen;
  }

  testWidgets('点击创建确认当前组字并去首尾空白，不使用上一次已提交文本', (tester) async {
    await open(tester);
    tester.testTextInput.enterText(' 春');
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: ' 春游 ',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 2, end: 3),
      ),
    );
    await tester.pump();
    expect(tester.state<InputState>(find.byType(AndroidInput)).isComposing, isTrue);
    await tester.tap(button('创建'));
    await tester.pumpAndSettle();
    expect(find.byType(AndroidDialogConfirm), findsNothing);
    expect(label('新相册：春游'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('横屏空名称的错误留在输入框下，取消不改旧相册，重新打开可用回车提交', (tester) async {
    final screen = await open(tester);
    tester.view.physicalSize = const Size(440, 244);
    tester.testTextInput.enterText('  ');
    await tester.pumpAndSettle();
    await tester.tap(button('创建'));
    await tester.pumpAndSettle();
    final error = label('相册名称不能为空');
    expect(error, findsOneWidget);
    expect(find.byType(AndroidMessage), findsNothing);
    expect(tester.getBottomLeft(error).dy, lessThanOrEqualTo(tester.getTopLeft(button('创建')).dy));
    expect(tester.state<InputState>(find.byType(AndroidInput)).focused, isTrue);
    await Evidence.save(tester, screen, 'album-inline');
    tester.testTextInput.enterText('临时');
    await tester.pumpAndSettle();
    expect(error, findsNothing);
    await tester.tap(button('取消'));
    await tester.pumpAndSettle();
    expect(label('新相册：旅行计划'), findsOneWidget);
    tester.view.physicalSize = const Size(400, 780);
    await tester.pumpAndSettle();
    await tester.tap(button('新建相册'));
    await tester.pumpAndSettle();
    expect(tester.state<InputState>(find.byType(AndroidInput)).text, isEmpty);
    tester.testTextInput.enterText('秋游');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(label('新相册：秋游'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}
