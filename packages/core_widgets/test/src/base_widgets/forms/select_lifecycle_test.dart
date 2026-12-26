import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  Widget host(Widget child) => ElTestApp(
    home: Center(child: SizedBox(width: 240, child: child)),
  );
  testWidgets('千项候选按可见缓存构建，键盘跳过禁用和循环，末项可揭示且不提前改值', (tester) async {
    final key = GlobalKey<SelectState<int>>();
    await tester.pumpWidget(
      host(
        Select<int>(
          key: key,
          value: 0,
          options: [for (var i = 0; i < 1000; i++) SelectOption(value: i, label: 'Option $i', disabled: i == 1)],
        ),
      ),
    );
    key.currentState!.triggerFocusNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(key.currentState!.activeOption!.value, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(key.currentState!.activeOption!.value, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(key.currentState!.activeOption!.value, 999);
    expect(key.currentState!.value, 0);
    expect(find.byKey(ValueKey(999)).hitTestable(), findsOneWidget);
    expect(
      tester
          .widgetList<Div>(find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.role?.name == 'menuItem'))
          .length,
      lessThan(30),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(key.currentState!.activeOption!.value, 0);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, false);
  });

  testWidgets('外部点击可聚焦其他输入框，旧候选回调、禁用/只读和卸载均不能继续提交', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final outside = FocusNode();
    addTearDown(outside.dispose);
    var calls = 0;
    Widget scene(bool disabled, bool readOnly, List<SelectOption<String>> options) => host(
      Column(
        mainAxisSize: .min,
        children: [
          Select<String>(key: key, options: options, disabled: disabled, readOnly: readOnly, onChanged: (_) => calls++),
          SizedBox(height: 120),
          Input(focusNode: outside, value: 'outside'),
        ],
      ),
    );
    final options = [SelectOption(value: 'a', label: 'Alpha')];
    await tester.pumpWidget(scene(false, false, options));
    key.currentState!.open();
    await tester.pumpAndSettle();
    final stale = tester.widget<Div>(find.byKey(ValueKey('a'))).semantics!.properties.onTap!;
    await tester.pumpWidget(scene(false, false, []));
    await tester.pumpAndSettle();
    stale();
    expect(calls, 0);
    await tester.tap(find.byType(Input));
    await tester.pumpAndSettle();
    expect(outside.hasPrimaryFocus, true);
    expect(key.currentState!.isOpen, false);
    await tester.pumpWidget(scene(false, true, options));
    key.currentState!.open();
    key.currentState!.setValue('a');
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, false);
    expect(calls, 0);
    await tester.pumpWidget(scene(false, false, options));
    key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.pumpWidget(scene(true, false, options));
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, false);
    await tester.pumpWidget(Div());
    stale();
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('非搜索文字定位与空格松开提交，系统返回仅收回面板', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    var changes = 0;
    await tester.pumpWidget(
      host(
        Select<String>(
          key: key,
          onChanged: (_) => changes++,
          options: [
            SelectOption(value: 'a', label: 'Alpha'),
            SelectOption(value: 'g', label: 'Gamma'),
          ],
        ),
      ),
    );
    key.currentState!.triggerFocusNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG, character: 'g');
    await tester.pumpAndSettle();
    expect(key.currentState!.activeOption!.value, 'g');
    expect(changes, 0);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
    expect(changes, 0);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(changes, 1);
    expect(key.currentState!.value, 'g');
    key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, false);
    expect(changes, 1);
    expect(tester.takeException(), isNull);
  });
}
