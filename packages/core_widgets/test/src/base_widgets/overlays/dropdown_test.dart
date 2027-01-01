import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  const target = Div(style: Style(width: 160, height: 40, bgColor: Color(0xffeeeeee)));
  final trigger = find.byWidget(target);

  testWidgets('短屏与键盘出现时滚动候选避让输入框，不遮挡触发器，键盘收回后恢复', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 600);
    addTearDown(tester.view.reset);
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Scaffold(
            style: const .new(),
            body: Center(
              child: Dropdown(
                popupKey: key,
                builder: (_) => const Scroll(primary: false, children: [SizedBox(height: 224)]),
                child: target,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    Rect panel() => key.currentState!.geometry!.panelRect;
    final original = panel();
    expect(original.height, 224);
    for (final keyboard in [280.0, 340.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pump();
      final bounds = tester.getRect(trigger);
      expect(panel().overlaps(bounds), isFalse);
      expect(panel().bottom, lessThanOrEqualTo(600 - keyboard - 8));
      expect(panel().height, bounds.top - 12);
      expect(trigger.hitTestable(), findsOneWidget);
    }
    tester.view.resetViewInsets();
    await tester.pump();
    expect(panel(), original);
  });

  testWidgets('默认不加动画，独立实例可替换和关闭过渡', (tester) async {
    Future<PopupTransition?> resolve([PopupTransition? transition]) async {
      await tester.pumpWidget(
        App(
          child: ElTestApp(
            home: Dropdown(transition: transition, builder: (_) => const SizedBox(), child: target),
          ),
        ),
      );
      return tester.widget<Popup>(find.byType(Popup)).transition;
    }

    expect(await resolve(), isNull);
    const slide = PopupTransition.slide();
    const local = PopupTransition.expand();
    expect(await resolve(slide), same(slide));
    expect(await resolve(local), same(local));
    expect(await resolve(), isNull);
  });

  testWidgets('点击按需构建，默认不窄于目标，面板内操作不自动关闭，Escape 收起', (tester) async {
    final changes = <bool>[];
    var presses = 0;
    var built = false;
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Center(
            child: Dropdown(
              onOpenChanged: changes.add,
              builder: (context) {
                built = true;
                return Button(onTap: (_) => presses++, child: '操作');
              },
              child: target,
            ),
          ),
        ),
      ),
    );
    expect(built, isFalse);
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    final panel = find.byType(Button);
    expect(tester.getTopLeft(panel), tester.getBottomLeft(trigger) + const Offset(0, 4));
    expect(tester.getSize(panel).width, tester.getSize(trigger).width);
    await tester.tap(panel);
    await tester.pumpAndSettle();
    expect(presses, 1);
    expect(changes, [true]);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(changes, [true, false]);
  });

  testWidgets('手动触发可按内容宽度在 RTL 起始边对齐，系统返回只关闭下拉', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Directionality(
            textDirection: .rtl,
            child: Center(
              child: Dropdown(
                popupKey: key,
                triggers: const {},
                matchMinWidth: false,
                spacing: 8,
                builder: (context) {
                  expect(Popup.of(context), same(key.currentState));
                  return const SizedBox(width: 100, height: 80);
                },
                child: target,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    final popup = key.currentState!;
    expect(popup.isOpen, isFalse);
    popup.open();
    await tester.pumpAndSettle();
    final rect = popup.geometry!.panelRect;
    expect(rect.width, 100);
    expect(rect.topRight, tester.getBottomRight(trigger) + const Offset(0, 8));
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(popup.isOpen, isFalse);
    expect(trigger, findsOneWidget);
  });

  testWidgets('筛选后点击最新候选和外壳空白保持编辑焦点，点击外部关闭并失焦', (tester) async {
    final key = GlobalKey<PopupState>();
    final editor = FocusNode();
    addTearDown(editor.dispose);
    String? selected;
    Widget host(String candidate) => App(
      child: ElTestApp(
        home: Center(
          child: Dropdown(
            popupKey: key,
            triggers: const {},
            popupBuilder: (_, child) => Padding(padding: const EdgeInsets.all(16), child: child),
            builder: (_) => Button(onTap: (_) => selected = candidate, child: candidate),
            child: SizedBox(width: 240, child: Editable(focusNode: editor, autofocus: true, maxLine: 1)),
          ),
        ),
      ),
    );
    await tester.pumpWidget(host('Flutter'));
    await tester.pump();
    final popup = key.currentState!..open();
    await tester.pumpAndSettle();
    await tester.tapAt(popup.geometry!.panelRect.topLeft + const Offset(8, 8));
    await tester.pump();
    expect(editor.hasPrimaryFocus, isTrue);
    tester.testTextInput.enterText('D');
    await tester.pumpWidget(host('Dart'));
    expect(key.currentState, same(popup));
    expect(tester.state<EditableState>(find.byType(Editable)).text, 'D');
    await tester.tap(find.byType(Button));
    await tester.pump();
    expect(selected, 'Dart');
    expect(editor.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(popup.isOpen, isTrue);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(popup.isOpen, isFalse);
    expect(editor.hasFocus, isFalse);
  });
}
