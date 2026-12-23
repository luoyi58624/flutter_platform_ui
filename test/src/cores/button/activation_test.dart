import 'package:base_ui/base_ui.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/layout.dart';
import 'support.dart';

void main() {
  testWidgets('指针、键盘和语义动作都先执行 onTap，允许取消 onPressed', (tester) async {
    final calls = <String>[];
    var cancel = true;
    await tester.pumpWidget(
      buttons(
        ElButton(
          autofocus: true,
          event: ElEvent(
            onTap: (event) {
              calls.add('tap');
              if (cancel) event.preventDefault();
            },
          ),
          onPressed: () => calls.add('press'),
          child: '执行',
        ),
      ),
    );
    await tester.pump();
    for (final prevent in [true, false]) {
      cancel = prevent;
      await tester.tap(buttonSurface);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      tester.widget<ElView>(buttonSurface).semantics!.properties.onTap!();
      expect(calls, [
        for (var i = 0; i < 4; i++) ...['tap', if (!prevent) 'press'],
      ]);
      calls.clear();
    }
  });

  testWidgets('祖先阻止 Enter 的默认点击时，按钮不会提前触发', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      buttons(
        ElView(
          event: ElEvent(onKeyDown: (e) => e.preventDefault()),
          child: ElButton(autofocus: true, onPressed: () => calls++, child: '执行'),
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(calls, 0);
    await tester.tap(buttonSurface);
    expect(calls, 1);
  });

  testWidgets('不安装预设也能使用按钮，加载只替换前缀，正文保持挂载', (tester) async {
    var calls = 0;
    const label = TestBox(width: 28, height: 16);
    Future<void> show({bool loading = false, bool disabled = false}) => tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: ElButton(
          loading: loading,
          disabled: disabled,
          leading: const IconData(0xe001),
          trailing: '→',
          onPressed: () => calls++,
          child: label,
        ),
      ),
    );
    await show();
    final element = tester.element(find.byWidget(label));
    await tester.tap(buttonSurface);
    await show(loading: true);
    expect(find.byType(ElProgressView), findsOneWidget);
    expect(find.byType(ElIcon), findsNothing);
    expect(tester.element(find.byWidget(label)), same(element));
    await tester.tap(buttonSurface);
    await show(disabled: true);
    expect(find.byType(ElProgressView), findsNothing);
    expect(find.byType(ElIcon), findsOneWidget);
    expect(tester.element(find.byWidget(label)), same(element));
    await tester.tap(buttonSurface);
    expect(calls, 1);
  });

  testWidgets('图标按钮切换品牌和加载状态时保留焦点与语义，激活使用最新回调', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final calls = <int>[];
    Future<void> show(int value, {bool loading = false, bool disabled = false}) => tester.pumpWidget(
      buttons(
        ElIconButton(
          icon: const IconData(0xe001),
          semanticLabel: '展开',
          focusNode: node,
          autofocus: true,
          loading: loading,
          disabled: disabled,
          onPressed: () => calls.add(value),
        ),
        components: ButtonComponents(value.isOdd),
      ),
    );
    await show(1);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await show(2, loading: true);
    expect(node.hasPrimaryFocus, isTrue);
    expect(find.byType(ElProgressView), findsOneWidget);
    final semantics = tester.widget<ElView>(buttonSurface).semantics!.properties;
    expect(semantics.label, '展开');
    expect(semantics.enabled, isFalse);
    expect(semantics.onTap, isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.tap(buttonSurface);
    await show(3);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await show(4);
    await tester.tap(buttonSurface);
    await show(5, disabled: true);
    await tester.tap(buttonSurface);
    expect(calls, [1, 3, 4]);
    expect(node.canRequestFocus, isFalse);
  });

  testWidgets('组内按钮支持空格取消与回车激活，禁用项不提供语义点击', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(
      buttons(
        ElButtonGroup<int>(
          onChanged: calls.add,
          children: const [
            ElOption(label: '左'),
            ElOption(label: '右', disabled: true),
          ],
        ),
      ),
    );
    await tester.tap(buttonSurface.first, kind: .mouse);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    expect(calls, [0]);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(calls, [0, 0]);
    expect(tester.widget<ElView>(buttonSurface.last).semantics!.properties.onTap, isNull);
  });
}
