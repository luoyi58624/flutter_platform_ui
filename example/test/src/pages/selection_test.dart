import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:example/src/pages/selection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('中文长按选区只显示基础命令，执行全选可选中整篇文章', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('zh', 'CN')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final article = await tester.runAsync(SelectionPage.loadArticle);
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    final entry = find.byWidgetPredicate((w) => w is Div && w.child == '长文本选中');
    await ScrollScope.reveal(tester.element(entry));
    await tester.tap(entry);
    await tester.pumpAndSettle();
    final body = find.descendant(of: find.byType(DocsSelection), matching: find.byType(Text)).first;
    expect(Localizations.localeOf(tester.element(body)).languageCode, 'zh');
    await tester.longPressAt(tester.getTopLeft(body) + const Offset(28, 9));
    await tester.pumpAndSettle();
    final toolbar = tester.widget<FloatingToolbar>(find.byType(FloatingToolbar));
    expect(toolbar.items.map((item) => item.title), ['复制', '全选']);
    await tester.tap(find.byWidgetPredicate((w) => w is Text && w.data == '全选').hitTestable());
    await tester.pumpAndSettle();
    final selection = tester.widget<DocsSelection>(find.byType(DocsSelection)).controller!;
    expect(selection.text, article!.join('\n'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
