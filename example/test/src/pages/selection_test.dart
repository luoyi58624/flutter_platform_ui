import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:example/src/pages/selection.dart';
import 'package:flutter/services.dart' show MethodChannel, SystemChannels;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('中文系统中示例使用本地化的命令和系统动作', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('zh', 'CN')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    const icons = MethodChannel('el/android_process_text_icons');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.processText, (_) async => {'assistant': '小布助手'});
    messenger.setMockMethodCallHandler(icons, (call) async {
      expect(call.arguments, ['assistant']);
      return {};
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.processText, null);
      messenger.setMockMethodCallHandler(icons, null);
    });
    await tester.runAsync(SelectionPage.loadArticle);
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate((w) => w is Div && w.child == '长文本选中'));
    await tester.pumpAndSettle();
    final body = find.descendant(of: find.byType(DocsSelection), matching: find.byType(Text)).first;
    expect(Localizations.localeOf(tester.element(body)).languageCode, 'zh');
    await tester.longPressAt(tester.getTopLeft(body) + const Offset(28, 9));
    await tester.pumpAndSettle();
    final toolbar = tester.widget<FloatingToolbar>(find.byType(FloatingToolbar));
    expect(toolbar.items.map((item) => item.title), ['复制', '分享', '全选', '小布助手']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
