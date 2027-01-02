import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:flutter/widgets.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/text.dart';
import '../support/stage.dart';

void main() {
  Widget view(
    GlobalKey<WinNavigationViewState<int>> state,
    ValueNotifier<int> page, {
    double width = 740,
    bool autofocus = false,
    bool rtl = false,
    FocusNode? contentFocus,
    Key? childKey,
  }) => WinStage.build(
    SizedBox(
      height: 320,
      child: ValueListenableBuilder(
        valueListenable: page,
        builder: (context, chosen, child) => WinNavigationView<int>(
          key: state,
          value: chosen,
          onChanged: (v) => page.value = v,
          collapseAt: 650,
          paneWidth: 236,
          autofocus: autofocus,
          paneHeader: const SizedBox(height: 56, child: Center(child: Text('主页'))),
          items: [
            for (int i = 0; i < 20; ++i)
              SelectOption(value: i, label: '选项 $i', leading: const WinIcon(.settings), disabled: i == 1),
          ],
          header: SizedBox(height: 48, child: Text('页面 $chosen')),
          child: SizedBox.expand(
            key: childKey,
            child: Center(
              child: SizedBox(width: 165, child: Input(focusNode: contentFocus)),
            ),
          ),
        ),
      ),
    ),
    width: width,
    fluent: true,
    rtl: rtl,
  );

  testWidgets('常驻导航按值定位，方向键跳过禁用、自动滚动，输入框焦点可达', (t) async {
    final state = GlobalKey<WinNavigationViewState<int>>();
    final page = ValueNotifier(0);
    final contentFocus = FocusNode();
    addTearDown(page.dispose);
    addTearDown(contentFocus.dispose);
    await t.pumpWidget(view(state, page, autofocus: true, contentFocus: contentFocus));
    await t.pumpAndSettle();
    expect(state.currentState!.isInline, isTrue);
    expect(find.semantics.byPredicate((node) => node.label == '选项 0' && node.flagsCollection.isButton), findsOne);
    expect(t.getCenter(find.winText('选项 1')).dy - t.getCenter(find.winText('选项 0')).dy, 48);
    await t.sendKeyEvent(.arrowDown);
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(page.value, 2);
    await t.sendKeyEvent(.end);
    await t.pumpAndSettle();
    expect(page.value, 2);
    expect(find.winText('选项 19').hitTestable(), findsOne);
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(page.value, 19);
    await t.sendKeyEvent(.tab);
    await t.pumpAndSettle();
    expect(contentFocus.hasFocus, isTrue);
    page.value = 0;
    await t.pumpAndSettle();
    expect(find.winText('选项 0').hitTestable(), findsOne);
    expect(contentFocus.hasFocus, isTrue);
    final row = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '选项 2');
    final activate = t.widget<Div>(row).semantics!.properties.onTap!;
    await t.pumpWidget(const SizedBox.shrink());
    activate();
    expect(page.value, 0);
  });

  testWidgets('窄窗口临时侧栏隔离正文、Esc 取消、点击选项提交，放宽后保留客户区', (t) async {
    final state = GlobalKey<WinNavigationViewState<int>>();
    final input = GlobalKey();
    final page = ValueNotifier(0);
    addTearDown(page.dispose);
    await t.pumpWidget(view(state, page, width: 375, childKey: input));
    await t.pumpAndSettle();
    final body = input.currentContext;
    final open = find.byWidgetPredicate((w) => w is WinCommandButton && w.tooltip == '打开导航');
    expect(find.winText('主页'), findsNothing);
    await t.tap(open);
    await t.pumpAndSettle();
    expect(state.currentState!.isPaneOpen, isTrue);
    expect(find.winText('主页'), findsOne);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    expect(state.currentState!.isPaneOpen, isFalse);
    await t.tap(open);
    await t.pumpAndSettle();
    await t.tapAt(t.getCenter(find.winText('选项 1')));
    await t.pumpAndSettle();
    expect(page.value, 0);
    expect(state.currentState!.isPaneOpen, isTrue);
    await t.tapAt(t.getCenter(find.winText('选项 3')));
    await t.pumpAndSettle();
    expect(page.value, 3);
    expect(state.currentState!.isPaneOpen, isFalse);
    await t.pumpWidget(view(state, page, childKey: input));
    await t.pumpAndSettle();
    expect(state.currentState!.isInline, isTrue);
    expect(input.currentContext, same(body));
    expect(t.getSize(find.byKey(input)).width, 740 - 236);
  });

  testWidgets('RTL 镜像侧栏，点遮罩只收起当前窗的临时导航', (t) async {
    final state = GlobalKey<WinNavigationViewState<int>>();
    final page = ValueNotifier(0);
    addTearDown(page.dispose);
    await t.pumpWidget(view(state, page, width: 410, rtl: true));
    await t.pumpAndSettle();
    state.currentState!.openPane();
    await t.pumpAndSettle();
    final rect = t.getRect(find.byKey(state));
    expect(t.getCenter(find.winText('主页')).dx, closeTo(rect.right - 118, 1));
    await t.tapAt(rect.centerLeft + const Offset(6, 0));
    await t.pumpAndSettle();
    expect(state.currentState!.isPaneOpen, isFalse);
    expect(page.value, 0);
  });

  testWidgets('现代标题栏的小图标仅在框架隐藏；返回、拖动和最小化相互独立', (t) async {
    final manager = WinWindowManager();
    addTearDown(manager.dispose);
    int count = 0;
    const icon = WinIcon(.settings, key: Key('icon'));
    const bg = ColoredBox(key: Key('top'), color: Color(0xffe6e6e6));
    final win = manager.open(
      id: 1,
      title: '设置',
      icon: icon,
      titleBar: const WinTitleBarStyle.modern(background: bg),
      size: const Size(390, 300),
      position: const Offset(5, 10),
      caption: WinCommandButton(
        key: const Key('previous'),
        style: const .new(width: 40, height: 32),
        onPressed: () => count++,
        child: const WinIcon(.back),
      ),
      child: const SizedBox.expand(key: Key('content')),
    );
    await t.pumpWidget(WinStage.build(WinWindowHost(manager: manager), width: 760));
    await t.pumpAndSettle();
    expect(win.icon, same(icon));
    expect(find.byKey(const Key('icon')), findsNothing);
    final rect = t.getRect(find.byKey(const Key('top')));
    expect(rect.height, 32);
    // 390 是逻辑宽度，左右窗框合计占两个物理像素。100% 缩放时客户区仍宽 388。
    expect((390 - rect.width) * t.view.devicePixelRatio, closeTo(2, .0001));
    expect(t.getTopLeft(find.byKey(const Key('content'))).dy, rect.bottom);
    await t.tap(find.byKey(const Key('previous')));
    await t.pumpAndSettle();
    expect(count, 1);
    await t.dragFrom(t.getCenter(find.winText('设置')), const .new(64, 28));
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.byKey(const Key('top'))).dx, greaterThan(rect.left));
    expect(count, 1);
    final min = find.byWidgetPredicate((w) => w is WinCommandButton && w.tooltip == '最小化');
    expect(t.getSize(min), const Size(40, 32));
    await t.tap(min);
    await t.pumpAndSettle();
    expect(win.minimized, isTrue);
  });
}
