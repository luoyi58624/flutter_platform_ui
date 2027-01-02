import 'package:core_widgets/cores.dart' show Div, RenderDiv;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  testWidgets('切换按钮只改变状态，键盘、读屏与禁用行为一致', (t) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final calls = <bool>[];
    final finder = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.toggled != null);
    Widget build(bool value, {bool disabled = false}) => WinStage.build(
      WinToggleButton(value: value, onChanged: disabled ? null : calls.add, focusNode: focus, child: '置顶'),
    );
    await t.pumpWidget(build(false));
    focus.requestFocus();
    await t.pumpAndSettle();
    final render = t.renderObject<RenderDiv>(finder);
    final off = render.committedResolvedStyle.box.bgColor;
    await t.sendKeyEvent(.space);
    expect(calls, [true]);
    await t.pumpWidget(build(true));
    await t.pumpAndSettle();
    expect(t.renderObject(finder), same(render));
    expect(focus.hasPrimaryFocus, isTrue);
    expect(render.committedResolvedStyle.box.bgColor, isNot(off));
    final props = t.widget<Div>(finder).semantics!.properties;
    expect(props.toggled, isTrue);
    props.onTap!();
    await t.pumpWidget(build(false, disabled: true));
    await t.pumpAndSettle();
    expect(t.widget<Div>(finder).semantics!.properties.onTap, isNull);
    await t.tap(finder);
    expect(calls, [true, false]);
  });

  testWidgets('分割按钮主命令与下拉互不误触，Alt+↓、F4 打开，Alt+F4 不劫持', (t) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final calls = <int>[];
    Widget build({bool disabled = false, bool main = true}) => WinStage.build(
      WinSplitButton(
        focusNode: focus,
        disabled: disabled,
        onPressed: main ? () => calls.add(1) : null,
        items: [.new(title: '保存副本', onPressed: () => calls.add(2))],
        child: '保存',
      ),
      width: 120,
    );
    await t.pumpWidget(build());
    final main = find.byType(WinCommandButton).first;
    final arrow = find.byType(WinCommandButton).last;
    expect(t.getRect(main).right, closeTo(t.getRect(arrow).left, .01));
    await t.tap(main);
    await t.pumpAndSettle();
    expect(calls, [1]);
    expect(find.byType(Menu), findsNothing);
    await t.tap(arrow);
    await t.pumpAndSettle();
    expect(find.byType(Menu), findsOne);
    await t.sendKeyEvent(.arrowDown);
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(calls, [1, 2]);
    for (final key in [LogicalKeyboardKey.f4, LogicalKeyboardKey.arrowDown]) {
      focus.requestFocus();
      await t.pumpAndSettle();
      await t.sendKeyDownEvent(.altLeft);
      await t.sendKeyEvent(key);
      await t.sendKeyUpEvent(.altLeft);
      await t.pumpAndSettle();
      if (key == .f4) {
        expect(find.byType(Menu), findsNothing);
        await t.sendKeyEvent(key);
        await t.pumpAndSettle();
      }
      expect(find.byType(Menu), findsOne);
      await t.sendKeyEvent(.escape);
      await t.pumpAndSettle();
    }
    await t.pumpWidget(build(main: false));
    await t.tap(main);
    await t.tap(arrow);
    await t.pumpAndSettle();
    expect(find.byType(Menu), findsOne);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    await t.pumpWidget(build(disabled: true));
    await t.tap(arrow);
    await t.pumpAndSettle();
    expect(find.byType(Menu), findsNothing);
    expect(calls, [1, 2]);
  });

  testWidgets('开关分割按钮：主段、菜单和外部值独立，展开期间不丢状态或触发开关', (t) async {
    final changes = <bool>[];
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var preset = false;
    var checked = false;
    Widget scene({bool readOnly = false, bool locked = false}) => WinStage.build(
      StatefulBuilder(
        builder: (_, set) => WinToggleSplitButton(
          focusNode: focus,
          menuLabel: '选择颜色',
          value: checked,
          onChanged: readOnly
              ? null
              : (v) => set(() {
                  changes.add(v);
                  checked = v;
                }),
          disabled: locked,
          items: [.new(title: '橙色', onPressed: () => preset = true)],
          child: '标记',
        ),
      ),
      width: 116,
      fluent: true,
    );
    final main = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.toggled != null);
    final arrow = find.byType(WinCommandButton);
    await t.pumpWidget(scene());
    final before = t.renderObject<RenderDiv>(main);
    final fill = before.committedResolvedStyle.box.bgColor;
    await t.tap(main);
    await t.pumpAndSettle();
    expect(changes, [true]);
    expect(t.renderObject(main), same(before));
    expect(before.committedResolvedStyle.box.bgColor, isNot(fill));
    expect(t.getRect(main).right, closeTo(t.getRect(arrow).left, .01));
    focus.requestFocus();
    await t.pumpAndSettle();
    await t.sendKeyEvent(.f4);
    await t.pumpAndSettle();
    expect(find.byType(Menu), findsOne);
    expect(t.widget<Div>(main).semantics!.properties.toggled, isTrue);
    await t.sendKeyEvent(.arrowDown);
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(preset, isTrue);
    expect(changes, [true]);
    await t.pumpWidget(scene(readOnly: true));
    await t.tap(main);
    await t.tap(arrow);
    await t.pumpAndSettle();
    expect(find.byType(Menu), findsOne);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    await t.pumpWidget(scene(locked: true));
    await t.tap(arrow);
    await t.pumpAndSettle();
    expect(find.byType(Menu), findsNothing);
    expect(changes, [true]);
  });

  testWidgets('并列按钮无论在哪一档 DPI，普通、下拉和分割的外框高度相同', (t) async {
    addTearDown(t.view.resetDevicePixelRatio);
    for (final ratio in [1.0, 1.25, 1.75, 2.0]) {
      t.view.devicePixelRatio = ratio;
      await t.pumpWidget(
        WinStage.build(
          Row(
            children: [
              Button(onTap: (_) {}, child: '存'),
              const WinDropDownButton(
                items: [.new(title: '格式')],
                child: '另存',
              ),
              WinSplitButton(
                items: const [.new(title: '格式')],
                onPressed: () {},
                child: '导出',
              ),
            ],
          ),
          width: 340,
        ),
      );
      final height = t.getSize(find.byType(Button)).height;
      expect(t.getSize(find.byType(WinDropDownButton)).height, closeTo(height, .01));
      expect(t.getSize(find.byType(WinSplitButton)).height, closeTo(height, .01));
    }
  });

  testWidgets('下拉按钮随时读取最新命令，空列表不展开，大字窄窗可开合', (t) async {
    final items = <MenuItem>[];
    await t.pumpWidget(WinStage.build(WinDropDownButton(getItems: () => items, child: '按修改时间排序'), width: 74, scale: 2));
    await t.tap(find.byType(WinCommandButton));
    await t.pumpAndSettle();
    expect(find.byType(Menu), findsNothing);
    items.add(const .new(title: '名称'));
    await t.tap(find.byType(WinCommandButton));
    await t.pumpAndSettle();
    expect(find.byType(Menu), findsOne);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('命令栏按整项溢出：状态、顺序、执行与二级命令不丢失，恢复宽度不重复', (t) async {
    final calls = <int>[];
    Widget frame(double width) => WinStage.build(
      WinCommandBar(
        commands: [
          for (var i = 0; i < 4; i++)
            .new(
              tooltip: '命令$i',
              child: const WinIcon(.copy),
              selected: i == 2,
              onPressed: i == 1 ? null : () => calls.add(i),
            ),
        ],
        secondary: const [.new(title: '设置')],
      ),
      width: width,
    );
    await t.pumpWidget(frame(96));
    final more = find.byType(WinMenuButton);
    List<MenuItem> menu() => t.widget<WinMenuButton>(more).getItems!();
    expect(menu().map((i) => i.title), ['命令2', '命令3', null, '设置']);
    expect(menu().first.selected, isTrue);
    expect(menu()[2].isDivider, isTrue);
    menu().first.onPressed!();
    await t.pumpWidget(frame(19));
    expect(menu()[1].disabled, isTrue);
    expect(menu(), hasLength(6));
    await t.tap(more);
    await t.pumpAndSettle();
    expect(find.byType(Menu), findsOne);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    await t.pumpWidget(frame(160));
    expect(menu().single.title, '设置');
    expect(find.byType(WinCommandButton), findsNWidgets(5));
    expect(calls, [2]);
  });

  testWidgets('命令栏直接挂载已有按钮，文字命令收纳时不重复显示题注', (t) async {
    final command = WinCommandButton(tooltip: '复制', child: '复制', onPressed: () {});
    Widget frame(double width) => WinStage.build(WinCommandBar(commands: [command]), width: width);
    await t.pumpWidget(frame(96));
    expect(find.byWidget(command), findsOne);
    await t.pumpWidget(frame(24));
    final item = t.widget<WinMenuButton>(find.byType(WinMenuButton)).getItems!().single;
    expect(item.title, '复制');
    expect(item.leading, isNull);
    expect(item.onPressed, same(command.onPressed));
  });

  testWidgets('宽命令按声明整项收纳，保留空间后仍能点按末项', (t) async {
    final calls = <int>[];
    final bar = WinCommandBar(
      commands: [
        .new(child: '复制名称', style: const .new(width: 88), onPressed: () => calls.add(1)),
        .new(child: 'A', onPressed: () => calls.add(2)),
        .new(child: 'B', onPressed: () => calls.add(3)),
      ],
    );
    Widget frame(double width) => WinStage.build(SizedBox(height: 28, child: bar), width: width);
    await t.pumpWidget(frame(116));
    expect(t.getSize(find.byWidget(bar.commands.first)), const Size(88, 28));
    final entries = t.widget<WinMenuButton>(find.byType(WinMenuButton)).getItems!();
    expect(entries.map((e) => e.title), ['A', 'B']);
    entries.last.onPressed!();
    await t.pumpWidget(frame(144));
    expect(find.byType(WinMenuButton), findsNothing);
    await t.tap(find.byWidget(bar.commands.last));
    expect(calls, [3, 3]);
  });

  testWidgets('命令栏键盘跳过不可用项，Home、End 和 RTL 左右方向不越栏', (t) async {
    for (final rtl in [false, true]) {
      final calls = <int>[];
      await t.pumpWidget(
        WinStage.build(
          WinCommandBar(
            commands: [
              for (var i = 0; i < 3; i++)
                .new(tooltip: '操作$i', child: const WinIcon(.add), onPressed: i == 1 ? null : () => calls.add(i)),
            ],
          ),
          rtl: rtl,
        ),
      );
      await t.tap(find.byType(WinCommandButton).first);
      await t.pumpAndSettle();
      for (final key in <LogicalKeyboardKey>[if (rtl) .arrowLeft else .arrowRight, .home, .end]) {
        await t.sendKeyEvent(key);
        await t.pump();
        await t.sendKeyEvent(.enter);
        await t.pumpAndSettle();
      }
      expect(calls, [0, 2, 0, 2]);
    }
  });
}
