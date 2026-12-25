import 'package:core_widgets/widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../support/layout.dart';

void main() {
  final buttonSurface = find.byType(Button);
  Widget buttons(Widget child) => Directionality(textDirection: .ltr, child: child);

  testWidgets('指针、键盘和读屏统一使用 event.onTap，缺省才使用简写', (tester) async {
    final calls = <String>[];
    for (final explicit in [true, false]) {
      await tester.pumpWidget(
        buttons(
          Button(
            autofocus: true,
            event: Event(onTap: explicit ? (_) => calls.add('event') : null),
            onTap: (_) => calls.add('tap'),
            child: '执行',
          ),
        ),
      );
      await tester.pump();
      await tester.tap(buttonSurface);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      tester.widget<Div>(buttonSurface).semantics!.properties.onTap!();
      expect(calls, List.filled(4, explicit ? 'event' : 'tap'));
      calls.clear();
    }
  });

  testWidgets('祖先阻止 Enter 的默认点击时，按钮不会提前触发', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      buttons(
        Div(
          event: Event(onKeyDown: (e) => e.preventDefault()),
          child: Button(autofocus: true, onTap: (_) => calls++, child: '执行'),
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(calls, 0);
    await tester.tap(buttonSurface);
    expect(calls, 1);
  });

  testWidgets('禁用期间保留正文，不响应点击或读屏激活，恢复后可再次点击', (tester) async {
    var calls = 0;
    const label = TestBox(width: 28, height: 16);
    Future<void> show({bool disabled = false}) => tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Button(disabled: disabled, onTap: (_) => calls++, child: label),
      ),
    );
    await show();
    final element = tester.element(find.byWidget(label));
    await tester.tap(buttonSurface);
    await show(disabled: true);
    final semantics = tester.widget<Button>(buttonSurface).semantics!.properties;
    expect(semantics.button, isTrue);
    expect(semantics.enabled, isFalse);
    expect(semantics.onTap, isNull);
    expect(tester.element(find.byWidget(label)), same(element));
    await tester.tap(buttonSurface);
    expect(calls, 1);
    await show();
    expect(tester.element(find.byWidget(label)), same(element));
    await tester.tap(buttonSurface);
    expect(calls, 2);
  });

  testWidgets('切换样式时保留图标正文、焦点与语义，激活使用最新回调', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final calls = <int>[];
    const icon = IconData(0xe001);
    Future<void> show(int value, {bool disabled = false}) => tester.pumpWidget(
      buttons(
        Center(
          child: Button(
            style: Style(minHeight: value.isOdd ? 24 : 44),
            semanticLabel: '展开',
            focusNode: node,
            autofocus: true,
            disabled: disabled,
            onTap: (_) => calls.add(value),
            child: icon,
          ),
        ),
      ),
    );
    await show(1);
    await tester.pump();
    expect(tester.widget<Button>(buttonSurface).child, icon);
    expect(tester.getSize(buttonSurface).height, 24);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await show(2);
    expect(node.hasPrimaryFocus, isTrue);
    expect(tester.widget<Button>(buttonSurface).child, icon);
    expect(tester.getSize(buttonSurface).height, 44);
    final semantics = tester.widget<Div>(buttonSurface).semantics!.properties;
    expect(semantics.label, '展开');
    expect(semantics.enabled, isTrue);
    semantics.onTap!();
    await show(3);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await show(4);
    await tester.tap(buttonSurface);
    await show(5, disabled: true);
    await tester.tap(buttonSurface);
    expect(calls, [1, 2, 3, 4]);
    expect(node.canRequestFocus, isFalse);
    expect(tester.widget<Div>(buttonSurface).semantics!.properties.onTap, isNull);
  });
}
