import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Dropdown;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final key = GlobalKey<PopupState>();

  testWidgets('两端默认连接展开但不更改基础 Dropdown 的无动效默认值，实例过渡优先', (tester) async {
    for (final raw in [true, false]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          raw
              ? Dropdown(popupKey: key, builder: (_) => SizedBox(), child: SizedBox(width: 100, height: 40))
              : AndroidDropdown(popupKey: key, builder: (_) => SizedBox(), child: SizedBox(width: 100, height: 40)),
        ),
      );
      expect(find.byWidgetPredicate((w) => w is Dropdown), findsOneWidget);
      expect(
        tester.widget<Popup>(find.byType(Popup)).transition,
        raw ? isNull : same(const PopupTransition.connected()),
      );
    }
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidDropdown(
          popupKey: key,
          transition: const PopupTransition.slide(),
          builder: (_) => SizedBox(),
          child: SizedBox(width: 100, height: 40),
        ),
      ),
    );
    expect(tester.widget<Popup>(find.byType(Popup)).transition, same(const PopupTransition.slide()));
  }, variant: TargetPlatformVariant({TargetPlatform.android, TargetPlatform.windows}));

  testWidgets('输入候选与外壳操作保持焦点、草稿和输入法，内容不自动关闭，Escape 关闭', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    String? selected;
    var count = 0;
    final editor = GlobalKey<InputState>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidDropdown(
          popupKey: key,
          triggers: {},
          builder: (context) => Column(
            mainAxisSize: .min,
            children: [
              AndroidButton(
                onTap: (_) {
                  selected = editor.currentState!.text;
                  count++;
                },
                child: '选择候选',
              ),
              AndroidButton(onTap: (_) => Popup.of(context).close(), child: '完成'),
            ],
          ),
          popupBuilder: (_, child) => AndroidCard(
            style: .new(padding: .all(16)),
            child: child,
          ),
          child: SizedBox(
            width: 240,
            child: AndroidInput(key: editor, focusNode: focus, autofocus: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    key.currentState!.open();
    await tester.pumpAndSettle();
    editor.currentState!.insertText('Dart');
    await tester.pump();
    final candidate = find.byWidgetPredicate((w) => w is AndroidButton && w.child == '选择候选');
    await tester.tap(candidate);
    await tester.pumpAndSettle();
    expect((selected, count), ('Dart', 1));
    expect(focus.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    expect(key.currentState!.isOpen, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    expect(editor.currentState!.text, 'Dart');
    expect(focus.hasPrimaryFocus, isTrue);
  });

  testWidgets('RTL 起始边对齐，内容宽度可独立，系统返回只关闭下拉且暗色主题保留', (tester) async {
    const target = SizedBox(key: ValueKey('target'), width: 180, height: 40);
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidDropdown(
          popupKey: key,
          triggers: {},
          matchMinWidth: false,
          spacing: 8,
          builder: (_) => Div(child: SizedBox(key: ValueKey('dark-content'), width: 120, height: 80)),
          child: target,
        ),
        direction: .rtl,
        brightness: .dark,
      ),
    );
    key.currentState!.open();
    await tester.pumpAndSettle();
    final g = key.currentState!.geometry!;
    expect(g.panelRect.topRight, tester.getBottomRight(find.byWidget(target)) + Offset(0, 8));
    expect(g.panelRect.width, 120);
    expect(Div.of(tester.element(find.byKey(ValueKey('dark-content')))).isDark, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    expect(find.byWidget(target), findsOneWidget);
  });
}
