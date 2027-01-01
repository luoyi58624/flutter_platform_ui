import 'package:core_widgets/cores.dart' show Div, RenderDiv;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../../../core_widgets/test/testing.dart' show RenderDivTestAccess;
import '../support/stage.dart';

void main() {
  final button = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);

  testWidgets('命令、链接和开关的旧读屏操作只访问当前回调，禁用和卸载时失效', (t) async {
    final hits = <String>[];
    Widget page(int revision, {bool disabled = false}) {
      void activate() => hits.add('命令$revision');
      void change(bool value) => hits.add('开关$revision-$value');
      final press = disabled ? null : activate;
      final toggle = disabled ? null : change;
      return WinStage.build(
        Column(
          mainAxisSize: .min,
          children: [
            WinCommandButton(onPressed: press, child: '新建'),
            WinCommandLink(title: '打开', onPressed: press),
            WinHyperlink('详细信息', onPressed: press),
            WinToggleButton(value: revision == 1, onChanged: toggle, child: '置顶'),
            WinToggleSplitButton(value: revision == 1, onChanged: toggle, child: '对齐'),
          ],
        ),
      );
    }

    await t.pumpWidget(page(0));
    final actions = [for (final div in t.widgetList<Div>(find.byType(Div))) ?div.semantics?.properties.onTap];
    expect(actions, hasLength(5));
    await t.pumpWidget(page(1));
    for (final run in actions) {
      run();
    }
    expect(hits, ['命令1', '命令1', '命令1', '开关1-false', '开关1-false']);
    await t.pumpWidget(page(2, disabled: true));
    for (final run in actions) {
      run();
    }
    await t.pumpWidget(page(3));
    await t.pumpWidget(const SizedBox.shrink());
    for (final run in actions) {
      run();
    }
    expect(hits, hasLength(5));
  });

  testWidgets('命令选中不换节点、不丢焦点；状态读者、读屏与最新回调一致', (t) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final calls = <bool>[];
    final reads = <bool>[];
    final icon = Builder(
      builder: (context) {
        reads.add(Div.of(context).isSelected);
        return const WinIcon(.list);
      },
    );
    Widget frame(bool selected, {bool disabled = false}) => WinStage.build(
      WinCommandButton(
        focusNode: focus,
        selected: selected,
        onPressed: disabled ? null : () => calls.add(selected),
        tooltip: '查看',
        style: const .new(width: 32, height: 28),
        child: icon,
      ),
    );
    await t.pumpWidget(frame(false));
    focus.requestFocus();
    await t.pumpAndSettle();
    final node = t.renderObject<RenderDiv>(button);
    final iconElement = t.element(find.byType(WinIcon));
    expect(focus.hasPrimaryFocus, isTrue);
    await t.pumpWidget(frame(true));
    await t.pumpAndSettle();
    expect(t.renderObject(button), same(node));
    expect(t.element(find.byType(WinIcon)), same(iconElement));
    expect(focus.hasPrimaryFocus, isTrue);
    expect(reads, [false, true]);
    final properties = t.widget<Div>(button).semantics!.properties;
    expect(properties.selected, isTrue);
    expect(properties.label, '查看');
    properties.onTap!();
    await t.sendKeyEvent(.enter);
    await t.pumpWidget(frame(false));
    await t.pumpAndSettle();
    await t.sendKeyEvent(.space);
    await t.pumpAndSettle();
    expect(calls, [true, true, false]);
    expect(reads.last, isFalse);
    await t.pumpWidget(frame(true, disabled: true));
    await t.pumpAndSettle();
    final disabled = t.widget<Div>(button).semantics!.properties;
    expect(disabled.selected, isTrue);
    expect(disabled.enabled, isFalse);
    expect(disabled.onTap, isNull);
    expect(focus.hasFocus, isFalse);
  });

  testWidgets('命令选中与悬停叠加不丢底色；按下、移出和松手只改变绘制', (t) async {
    Widget command(bool selected) => WinStage.build(
      WinCommandButton(style: const .new(width: 52, height: 28), selected: selected, onPressed: () {}, child: '表格'),
    );
    await t.pumpWidget(command(false));
    await t.pumpAndSettle();
    final mouse = await t.createGesture(kind: .mouse);
    addTearDown(mouse.removePointer);
    final point = t.getCenter(button);
    await mouse.addPointer(location: point);
    await t.pumpAndSettle();
    final render = t.renderObject<RenderDiv>(button);
    Color? fill() => render.committedResolvedStyle.box.bgColor;
    final hover = fill();
    final layouts = render.debugLayoutCount;
    await t.pumpWidget(command(true));
    await t.pumpAndSettle();
    final selectedHover = fill();
    expect(selectedHover, isNot(hover));
    await mouse.down(point);
    await t.pumpAndSettle();
    expect(fill(), isNot(selectedHover));
    await mouse.up();
    await t.pumpAndSettle();
    expect(fill(), selectedHover);
    await mouse.moveTo(.zero);
    await t.pumpAndSettle();
    expect(fill(), isNot(selectedHover));
    expect(render.debugLayoutCount, layouts);
  });

  testWidgets('任务栏和日期按钮显式提供的背景与悬停优先，不被默认选中色覆盖', (t) async {
    const normal = Color(0xff7e3737), hover = Color(0xff4355a1);
    await t.pumpWidget(
      WinStage.build(
        WinCommandButton(
          selected: true,
          style: const .new(
            width: 32,
            height: 28,
            bgColor: normal,
            onHover: .new(bgColor: hover),
          ),
          onPressed: () {},
          child: '15',
        ),
      ),
    );
    final node = t.renderObject<RenderDiv>(button);
    expect(node.committedResolvedStyle.box.bgColor, normal);
    final pointer = await t.createGesture(kind: .mouse);
    addTearDown(pointer.removePointer);
    await pointer.addPointer(location: t.getCenter(button));
    await t.pumpAndSettle();
    expect(node.committedResolvedStyle.box.bgColor, hover);
  });
}
