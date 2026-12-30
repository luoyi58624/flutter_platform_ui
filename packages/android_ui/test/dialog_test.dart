import 'package:android_ui/src/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final origin = GlobalKey();
  final dialog = find.byType(AndroidDialog);

  Future<BuildContext> mount(WidgetTester tester, {Style? style, Brightness brightness = .light}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(360, 720);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox.expand(key: origin),
        style: style,
        brightness: brightness,
      ),
    );
    return origin.currentContext!;
  }

  Div surface(WidgetTester tester) => tester.widget<Div>(find.descendant(of: dialog, matching: find.byType(Div)).first);

  testWidgets('旧版 322 宽、4 圆角和 24 海拔，150ms 原位进退透明度逐帧一致', (tester) async {
    final context = await mount(tester);
    var builds = 0;
    final result = AndroidDialog.show<int>(
      context,
      builder: (_) => AndroidDialog(
        title: '标题',
        child: Builder(
          builder: (_) {
            builds++;
            return SizedBox(height: 50);
          },
        ),
      ),
    );
    await tester.pump();
    final fade = find.ancestor(of: dialog, matching: find.byType(FadeTransition)).first;
    final rect = tester.getRect(dialog);
    expect(rect.width, 322);
    expect(rect.center, Offset(180, 360));
    expect(surface(tester).style!.borderRadius, BorderRadius.circular(4));
    expect(surface(tester).style!.boxShadow, AndroidShadow.elevation(24));
    await tester.pump(Duration(milliseconds: 75));
    expect(tester.widget<FadeTransition>(fade).opacity.value, closeTo(.75, .001));
    expect(tester.getRect(dialog), rect);
    final count = builds;
    await tester.pump(Duration(milliseconds: 75));
    Navigator.of(context).pop(3);
    await tester.pump();
    await tester.pump(Duration(milliseconds: 75));
    expect(tester.widget<FadeTransition>(fade).opacity.value, closeTo(.25, .001));
    expect(tester.getRect(dialog), rect);
    expect(builds, count);
    await tester.pumpAndSettle();
    expect(await result, 3);
  });

  testWidgets('标题区分于 16 号输入内容并标注标题语义，保留正文留白、操作区和独立 Scroll', (tester) async {
    final context = await mount(tester);
    final result = AndroidDialog.show<void>(
      context,
      builder: (_) => AndroidDialog(title: '标题', child: '正文', footer: SizedBox(height: 36)),
    );
    await tester.pumpAndSettle();
    final heading = find.byWidgetPredicate((w) => w is Div && w.child == '标题');
    final body = find.byWidgetPredicate((w) => w is Div && w.child == '正文');
    final hs = tester.widget<Div>(heading).style!;
    expect(hs.padding, EdgeInsets.fromLTRB(24, 18, 24, 0));
    expect((hs.fontSize, hs.fontWeight, hs.lineHeight), (20, FontWeight.w500, 1.4));
    expect(tester.widget<Div>(heading).semantics!.properties.header, isTrue);
    final scroll = tester.widget<Scroll>(find.ancestor(of: body, matching: find.byType(Scroll)).first);
    expect((scroll.children.single as Padding).padding, EdgeInsets.fromLTRB(24, 8, 24, 0));
    expect(Div.of(tester.element(body)).textStyle.color, Color(0x99000000));
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await result;
    final custom = Scroll(
      primary: false,
      children: [Padding(padding: .all(3), child: SizedBox(height: 60))],
    );
    final second = AndroidDialog.show<void>(context, builder: (_) => AndroidDialog(child: custom));
    await tester.pumpAndSettle();
    expect(find.descendant(of: dialog, matching: find.byType(Scroll)), findsOneWidget);
    expect((tester.widget<Scroll>(find.byWidget(custom)).children.single as Padding).padding, EdgeInsets.all(3));
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await second;
  });

  testWidgets('旋转时键盘变矮但视口更短，末尾编辑器不丢组字；主动滚动不会被拽回', (tester) async {
    final context = await mount(tester);
    final result = AndroidDialog.show<void>(
      context,
      builder: (_) => AndroidDialog(
        title: '编辑资料',
        footer: const SizedBox(height: 48),
        child: const Column(mainAxisSize: .min, children: [SizedBox(height: 190), AndroidInput(autofocus: true)]),
      ),
    );
    await tester.pumpAndSettle();
    final input = find.byType(AndroidInput);
    final state = tester.state<InputState>(input);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '周',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 1),
      ),
    );
    tester.view.viewInsets = FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    tester.view.physicalSize = Size(720, 320);
    tester.view.viewInsets = FakeViewPadding(bottom: 154);
    await tester.pumpAndSettle();
    final scroll = find.descendant(of: dialog, matching: find.byType(Scroll)).first;
    final frame = tester.getRect(scroll);
    expect(tester.getTopLeft(input).dy, greaterThanOrEqualTo(frame.top));
    expect(tester.getBottomRight(input).dy, lessThanOrEqualTo(frame.bottom));
    expect(tester.state<InputState>(input), same(state));
    expect(state.focused && state.isComposing, isTrue);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    final position = Scroll.maybeOf(tester.element(input), axis: .vertical)!;
    position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(input).dy, greaterThan(frame.bottom));
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await result;
  });

  testWidgets('内层滚动区独自改变行程，不把当前焦点强行拉回对话框正文', (tester) async {
    final context = await mount(tester);
    final outer = GlobalKey<ScrollState>(), inner = GlobalKey<ScrollState>();
    final focus = FocusNode();
    final space = ValueNotifier(300.0);
    addTearDown(focus.dispose);
    addTearDown(space.dispose);
    final result = AndroidDialog.show<void>(
      context,
      builder: (_) => AndroidDialog(
        child: Scroll(
          key: outer,
          children: [
            const SizedBox(height: 900),
            SizedBox(
              height: 100,
              child: ValueListenableBuilder(
                valueListenable: space,
                builder: (_, height, _) => Scroll(
                  key: inner,
                  children: [
                    SizedBox(height: height),
                    Focus(focusNode: focus, child: const SizedBox(height: 32)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    focus.requestFocus();
    await tester.pumpAndSettle();
    inner.currentState!.jumpTo(0);
    outer.currentState!.jumpTo(0);
    await tester.pumpAndSettle();
    space.value = 600;
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(inner.currentState!.maxScrollExtent, 532);
    expect(inner.currentState!.offset, 0);
    expect(outer.currentState!.offset, 0);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await result;
  });

  testWidgets('根路由继承公共暗色主题，透明面板传递合成底色，实例样式及零海拔优先', (tester) async {
    final context = await mount(
      tester,
      brightness: .dark,
      style: .new(
        vars: {Tokens.dialog: Style(borderRadius: .circular(12), bgColor: .new(0xff123456))},
      ),
    );
    const marker = SizedBox(key: ValueKey('marker'), height: 30);
    final result = AndroidDialog.show<void>(
      context,
      useRootNavigator: true,
      builder: (_) => AndroidDialog(
        style: .new(bgColor: .new(0x80000000), boxShadow: [], color: .new(0xffabcdef)),
        child: marker,
      ),
    );
    await tester.pumpAndSettle();
    final vars = Div.of(tester.element(find.byWidget(marker)));
    expect(vars.isDark, isTrue);
    final backdrop = Color.alphaBlend(const Color(0x99000000), const Color(0xff181818));
    expect(vars.currentBgColor, Color.alphaBlend(const Color(0x80000000), backdrop));
    expect(vars.currentColor, Color(0xffabcdef));
    expect(surface(tester).style!.boxShadow, isEmpty);
    expect(surface(tester).style!.borderRadius, BorderRadius.circular(12));
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await result;
  });

  testWidgets('小屏键盘收缩时正文滚动，横屏限宽和停靠响应尺寸变化', (tester) async {
    final context = await mount(tester);
    tester.view.viewInsets = FakeViewPadding(bottom: 420);
    final result = AndroidDialog.show<void>(
      context,
      builder: (_) => AndroidDialog(title: '长正文', child: '内容\n' * 100),
    );
    await tester.pumpAndSettle();
    final rect = tester.getRect(dialog);
    expect(rect.top, greaterThanOrEqualTo(10));
    expect(rect.bottom, lessThanOrEqualTo(290));
    final states = tester.stateList<ScrollState>(find.descendant(of: dialog, matching: find.byType(Scroll)));
    expect(states.map((s) => s.maxScrollExtent), contains(greaterThan(1000)));
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await result;
    tester.view.viewInsets = FakeViewPadding();
    tester.view.physicalSize = Size(900, 600);
    await tester.pump();
    final side = AndroidDialog.show<void>(
      context,
      placement: .left,
      builder: (_) => AndroidDialog(child: '停靠'),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(dialog).width, 560);
    expect(tester.getTopLeft(dialog).dx, 10);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await side;
    expect(tester.takeException(), isNull);
  });
}
