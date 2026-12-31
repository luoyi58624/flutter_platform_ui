import 'package:core_widgets/cores.dart' show Div, DocsSelection, FloatingToolbar, Menu, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  final field = find.byType(CupertinoTextField);
  final bar = find.byType(CupertinoTextSelectionToolbar);
  final lens = find.byType(CupertinoMagnifier);
  final menu = find.byType(Menu);
  const text = 'hello world again';
  const document = DocsSelection(
    child: Div(
      style: .new(fontSize: 18, fontFamily: 'Ahem', lineHeight: 1),
      child: text,
    ),
  );
  Finder caption(String text) =>
      find.byWidgetPredicate((w) => w is Text && (w.data ?? w.textSpan?.toPlainText()) == text);
  Widget host({
    CupertinoVersion version = .ios26,
    CupertinoSelectionActionsBuilder? actions,
    bool readOnly = false,
    bool secure = false,
    Widget? body,
  }) {
    Components.instance = CupertinoComponents(
      version: version,
      selectionStyle: CupertinoSelectionStyle(additionalActions: actions),
    );
    return App(
      child: CupertinoApp(
        home: CupertinoPageScaffold(
          child: Center(
            child: SizedBox(
              width: 480,
              child:
                  body ??
                  CupertinoTextField(
                    value: text,
                    obscureText: secure,
                    readOnly: readOnly,
                    style: const .new(fontFamily: 'Ahem', fontSize: 16),
                  ),
            ),
          ),
        ),
      ),
    );
  }

  Offset at(WidgetTester tester, int index) =>
      tester.state<InputState>(field).rectAtOffset(index, global: true)!.center;

  String? Function() clipboard(WidgetTester tester) {
    String? data;
    final mock = tester.binding.defaultBinaryMessenger;
    mock.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') data = (call.arguments as Map)['text'] as String?;
      if (call.method == 'Clipboard.getData') return {'text': data};
      if (call.method == 'Clipboard.hasStrings') return {'value': data != null};
      return null;
    });
    addTearDown(() => mock.setMockMethodCallHandler(SystemChannels.platform, null));
    return () => data;
  }

  for (final version in CupertinoVersion.values) {
    testWidgets('$version 在安卓触摸编辑器，按住拖选出现 iOS 镜框和手柄，点击复制真实文本', (tester) async {
      final read = clipboard(tester);
      await tester.pumpWidget(host(version: version));
      await tester.pumpAndSettle();
      final start = at(tester, 7);
      final drag = await tester.startGesture(start);
      await tester.pump(const .new(milliseconds: 600));
      await drag.moveBy(const .new(26, 0));
      await tester.pumpAndSettle();
      expect(lens, findsOneWidget);
      expect(bar, findsNothing);
      final mirror = tester.widget<RawMagnifier>(find.byType(RawMagnifier));
      expect(mirror.size, const Size(80, 47.5));
      expect(mirror.focalPointOffset.dy, closeTo(49.75, 1));
      final first = tester.getCenter(lens);
      await drag.moveBy(const .new(24, 0));
      await tester.pumpAndSettle();
      expect(tester.getCenter(lens).dx - first.dx, closeTo(24, .1));
      await drag.up();
      await tester.pumpAndSettle();
      expect(lens, findsNothing);
      expect(bar, findsOneWidget);
      final handles = find.byKey(const ValueKey('selection-handle-visual'));
      expect(handles, findsNWidgets(2));
      expect(tester.getSize(handles.first).width, 12);
      final control = tester.widget<FloatingToolbar>(find.byType(FloatingToolbar));
      expect(control.items.map((item) => item.title), contains('Copy'));
      await tester.tap(caption('Copy').hitTestable());
      await tester.pumpAndSettle();
      expect(read(), startsWith('world'));
      expect(bar, findsNothing);
    }, variant: TargetPlatformVariant.only(.android));
  }

  testWidgets('长按拖出输入框下方，镜框持续取样当前行，横移和回到文字时不重新入场', (tester) async {
    clipboard(tester);
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    final start = at(tester, 7);
    final drag = await tester.startGesture(start);
    await tester.pump(const .new(milliseconds: 600));
    await drag.moveBy(const .new(24, 0));
    await tester.pumpAndSettle();
    final mirror = tester.element(lens);
    final first = tester.getCenter(lens);
    for (final dy in [96.0, 220.0, 0.0]) {
      await drag.moveTo(start.translate(48, dy));
      await tester.pumpAndSettle();
      expect(lens, findsOneWidget);
      expect(tester.element(lens), same(mirror));
      final center = tester.getCenter(lens);
      expect(center.dx - first.dx, closeTo(24, .1));
      expect(center.dy - first.dy, inInclusiveRange(-.1, 5));
      final glass = tester.widget<CupertinoMagnifier>(lens);
      expect(glass.opacity, 1);
      expect((center + glass.focalPointOffset).dy, closeTo(start.dy, 1));
      expect(bar, findsNothing);
    }
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(lens, findsNothing);
  }, variant: TargetPlatformVariant.only(.android));

  testWidgets('正文手柄拖到文字外侧仍显示行尾内容，松手才收起镜框', (tester) async {
    clipboard(tester);
    await tester.pumpWidget(host(version: .ios18, body: document));
    await tester.pumpAndSettle();
    final start = tester.getTopLeft(find.byType(DocsSelection));
    await tester.longPressAt(start.translate(130, 9));
    await tester.pumpAndSettle();
    final handle = find.byKey(const ValueKey('selection-handle-visual')).last;
    final drag = await tester.startGesture(tester.getCenter(handle));
    await drag.moveBy(const .new(24, 0));
    await tester.pumpAndSettle();
    expect(lens, findsOneWidget);
    await drag.moveTo(start.translate(560, 160));
    await tester.pumpAndSettle();
    expect(lens, findsOneWidget);
    expect(bar, findsNothing);
    final sample = tester.getCenter(lens) + tester.widget<CupertinoMagnifier>(lens).focalPointOffset;
    expect(sample.dx, closeTo(start.dx + text.length * 18, 1));
    expect(sample.dy, closeTo(start.dy + 9, 1));
    await drag.up();
    await tester.pumpAndSettle();
    expect(lens, findsNothing);
    expect(bar, findsOneWidget);
  }, variant: TargetPlatformVariant.only(.iOS));

  testWidgets('子主题沿用操作，追加命令替换当前范围；已关闭的菜单不能覆盖下一轮选区', (tester) async {
    clipboard(tester);
    late SelectionMenuState active;
    await tester.pumpWidget(
      host(
        actions: (_, state) {
          active = state;
          final selected = state.selectedText;
          return [
            if (state.canReplace && selected != null)
              .new(child: 'Caps', onPressed: () => state.replace(selected.toUpperCase())),
          ];
        },
        body: const CupertinoTheme(
          data: .new(brightness: .dark),
          child: CupertinoTextField(value: 'hello world again'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPressAt(at(tester, 7));
    await tester.pumpAndSettle();
    expect(active.selectedText, 'world');
    final old = active;
    await tester.tap(caption('Caps').hitTestable());
    await tester.pumpAndSettle();
    final state = tester.state<InputState>(field);
    expect(state.text, 'hello WORLD again');
    expect(old.isActive, isFalse);
    await tester.longPressAt(at(tester, 2));
    await tester.pumpAndSettle();
    expect(active.selectedText, 'hello');
    old.replace('late');
    await tester.pumpAndSettle();
    expect(state.text, 'hello WORLD again');
    active.close();
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
  });

  testWidgets('只读和密码框不暴露越权命令；右键沿用纵向命令菜单', (tester) async {
    clipboard(tester);
    await tester.pumpWidget(host(readOnly: true));
    await tester.pumpAndSettle();
    await tester.longPressAt(at(tester, 7));
    await tester.pumpAndSettle();
    final items = tester.widget<FloatingToolbar>(find.byType(FloatingToolbar)).items;
    expect(items.map((e) => e.title), contains('Copy'));
    expect(items.map((e) => e.title), isNot(anyOf(contains('Paste'), contains('Cut'))));
    // 只读正文的右键菜单仅在选中范围内打开。
    final middle = Offset.lerp(at(tester, 6), at(tester, 11), .5)!;
    await tester.tapAt(middle, kind: .mouse, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(menu, findsOneWidget);
    expect(bar, findsNothing);
    await tester.tapAt(const .new(30, 30));
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    await tester.pumpWidget(host(secure: true));
    await tester.pumpAndSettle();
    await tester.longPressAt(at(tester, 5));
    await tester.pumpAndSettle();
    for (final toolbar in tester.widgetList<FloatingToolbar>(find.byType(FloatingToolbar))) {
      expect(toolbar.items.map((e) => e.title), isNot(anyOf(contains('Copy'), contains('Cut'))));
    }
  });

  testWidgets('正文不需要编辑器也能选词，工具栏外松手不执行复制', (tester) async {
    final read = clipboard(tester);
    await tester.pumpWidget(host(body: document));
    await tester.pumpAndSettle();
    await tester.longPressAt(tester.getTopLeft(find.byType(DocsSelection)) + const .new(120, 10));
    await tester.pumpAndSettle();
    expect(bar, findsOneWidget);
    final copy = caption('Copy').hitTestable();
    final drag = await tester.startGesture(tester.getCenter(copy));
    await drag.moveBy(const .new(0, -90));
    await drag.up();
    await tester.pumpAndSettle();
    expect(read(), isNull);
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(read(), 'world');
  });
}
