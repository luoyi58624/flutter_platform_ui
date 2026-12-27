import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  final editor = find.byType(Editable);

  Future<void> tap(WidgetTester tester, String text) async {
    await ScrollScope.reveal(tester.element(label(text)));
    await tester.tap(label(text));
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(MainApp());
    await tester.pumpAndSettle();
    await tap(tester, '编辑器');
  }

  testWidgets('工具栏操作当前选区，插入、清空和切换换行不丢失编辑历史', (tester) async {
    await open(tester);
    final state = tester.state<EditableState>(editor);
    final original = state.text;
    expect(tester.widget<Button>(label('撤销')).disabled, isTrue);
    await tap(tester, '全选');
    expect(label('已选 ${original.characters.length} 个字符'), findsOneWidget);
    await tap(tester, '插入日期');
    final date = state.text;
    expect(date, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    expect(state.focused, isTrue);
    await tap(tester, '撤销');
    expect(state.text, original);
    await tap(tester, '重做');
    expect(state.text, date);
    await tap(tester, '关闭换行');
    expect(tester.widget<Editable>(editor).softWrap, isFalse);
    await tap(tester, '清空');
    expect(state.text, isEmpty);
    expect(tester.widget<Button>(label('清空')).disabled, isTrue);
    await tap(tester, '撤销');
    expect(state.text, date);
    await tap(tester, '撤销');
    expect(state.text, original);
    await tester.tap(find.byKey(ValueKey('back')));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
  });

  testWidgets('窄屏工具栏保持单行，编辑区跟随窗口高度和软键盘调整', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(320, 640);
    addTearDown(tester.view.reset);
    await open(tester);
    final before = tester.getRect(editor);
    final toolbarY = tester.getCenter(label('撤销')).dy;
    expect(before.top, greaterThan(toolbarY));
    expect(before.bottom, closeTo(640, 20));
    await tap(tester, '关闭换行');
    expect(tester.getCenter(label('自动换行')).dy, toolbarY);
    tester.view.physicalSize = Size(320, 720);
    await tester.pumpAndSettle();
    expect(tester.getSize(editor).height, before.height + 80);
    tester.view.viewInsets = FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    expect(tester.getSize(editor).height, before.height + 80 - 280);
    final state = tester.state<EditableState>(editor);
    state.insertText('\n长文' * 60);
    await tester.pumpAndSettle();
    expect(state.scrollController.position.maxScrollExtent, greaterThan(0));
    expect(tester.getCenter(label('自动换行')).dy, toolbarY);
    expect(tester.getRect(editor).top, before.top);
  });
}
