import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  Finder row(String label) => find.byWidgetPredicate((w) => w is Div && w.focusNode != null && w.child == label);
  Widget host(Widget child, {TextDirection direction = .ltr}) => App(
    child: ElTestApp(
      home: Directionality(
        textDirection: direction,
        child: Center(child: child),
      ),
    ),
  );
  final items = [
    Option(value: 'a', label: 'A'),
    Option(value: 'b', label: 'B', disabled: true),
    Option(value: 'c', label: 'C'),
  ];

  testWidgets('基础按钮与按钮组共享主题，局部更新时焦点仍按项保留', (tester) async {
    final group = ButtonGroup<int>(
      itemStyleBuilder: (_, index) => index == 1 ? const .new(fontSize: 13) : null,
      children: [
        .new(value: 1, label: 'A'),
        .new(value: 2, label: 'B'),
      ],
    );
    Widget scene(ButtonThemeData? theme) => host(
      Div(
        style: .new(vars: {Tokens.button: ?theme}),
        child: Column(
          mainAxisSize: .min,
          children: [
            Button(child: 'Save'),
            group,
          ],
        ),
      ),
    );
    await tester.pumpWidget(scene(null));
    final natural = tester.getSize(row('A')).height;
    expect(tester.widget<Div>(row('A')).style?.padding?.horizontal, greaterThan(0));
    expect(tester.widget<Div>(row('B')).style?.padding, isNull);
    expect(tester.widget<Div>(row('A')).style?.onSelected?.bgColor, isNotNull);
    expect(tester.widget<Div>(row('A')).style?.onDisabled, isNotNull);
    final focus = tester.widget<Div>(row('A')).focusNode;
    for (final height in [48.0, 56.0]) {
      await tester.pumpWidget(
        scene(
          .new(minHeight: height, rounded: 12, fontSize: 17, iconSize: 22, bgColor: .new(0xffeeeeee), borderWidth: 2),
        ),
      );
      expect(tester.getSize(row('A')).height, height);
      expect(tester.getSize(find.byType(Button)).height, height);
      final outer = tester.renderObject<RenderDiv>(find.byWidget(group)).committedResolvedStyle.box;
      expect(outer.borderRadius, BorderRadius.circular(12));
      final first = tester.renderObject<RenderDiv>(row('A')).committedResolvedStyle;
      expect(first.box.bgColor, const Color(0xffeeeeee));
      expect(first.box.border!.borderTop.borderWidth, 2);
      expect(first.textStyle.fontSize, 17);
      expect(first.inheritedBox.iconSize, 22);
      expect(tester.renderObject<RenderDiv>(row('B')).committedResolvedStyle.textStyle.fontSize, 13);
      expect(tester.widget<Div>(row('B')).style?.bgColor, isNull);
    }
    await tester.pumpWidget(scene(null));
    expect(tester.getSize(row('A')).height, natural);
    expect(tester.widget<Div>(row('A')).focusNode, same(focus));
  });

  testWidgets('纵向铺满组中，单项样式替换共享样式，共享样式替换主题', (tester) async {
    await tester.pumpWidget(
      host(
        Div(
          style: const .new(vars: {Tokens.button: ButtonThemeData(minHeight: 40, blockMinHeight: 56, fontSize: 16)}),
          child: ButtonGroup<int?>.single(
            mandatory: true,
            itemStyleBuilder: (_, index) => index == 1 ? const .new(height: 30) : null,
            axis: .vertical,
            block: true,
            itemStyle: const .new(height: 38, fontSize: 15),
            children: [
              .new(value: 1, label: 'A'),
              .new(value: 2, label: 'B'),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(row('A')).height, 38);
    expect(tester.getSize(row('B')).height, 30);
    expect(tester.widget<Div>(row('A')).style?.minHeight, isNull);
    expect(tester.widget<Div>(row('B')).style?.fontSize, isNull);
  });

  testWidgets('按实际内容对齐交叉轴，无需向自定义子项查询固有尺寸', (tester) async {
    var calls = 0;
    final group = find.byType(ButtonGroup<int>);
    for (final axis in Axis.values) {
      for (final block in [false, true]) {
        await tester.pumpWidget(
          host(
            ButtonGroup<int>(
              itemStyle: const .new(padding: .zero, minWidth: 0, minHeight: 0),
              onChanged: (_) => calls++,
              axis: axis,
              block: block,
              children: [
                .new(value: 1, label: 'A'),
                .new(value: 2, label: LayoutBuilder(builder: (_, _) => const SizedBox(width: 96, height: 60))),
              ],
            ),
            direction: .rtl,
          ),
        );
        expect(tester.takeException(), isNull);
        final first = tester.getRect(row('A'));
        final outer = tester.getRect(group);
        if (axis == .horizontal) {
          expect(first.height, 60);
          expect(first.top, outer.top);
          expect(first.right, outer.right);
          if (block) expect(first.width, outer.width / 2);
        } else {
          expect(first.left, outer.left);
          expect(first.right, outer.right);
          expect(first.width, block ? tester.view.physicalSize.width / tester.view.devicePixelRatio : 96);
        }
        await tester.tapAt(first.topLeft + const Offset(2, 2));
        await tester.pumpAndSettle();
      }
    }
    expect(calls, 4);
  });

  testWidgets('短项内容单独变大或缩小时，整组跟随调整交叉轴尺寸', (tester) async {
    final extent = ValueNotifier(18.0);
    addTearDown(extent.dispose);
    final group = find.byType(ButtonGroup<int>);
    // 纵向 block 的宽度始终由父级决定，其余模式按内容调整。
    for (final (axis, block) in [(Axis.horizontal, false), (Axis.horizontal, true), (Axis.vertical, false)]) {
      await tester.pumpWidget(
        host(
          ButtonGroup<int>(
            itemStyle: const .new(padding: .zero, minWidth: 0, minHeight: 0),
            axis: axis,
            block: block,
            children: [
              .new(value: 0, label: const SizedBox.square(dimension: 56)),
              .new(
                value: 1,
                label: ValueListenableBuilder<double>(
                  valueListenable: extent,
                  builder: (_, value, _) => SizedBox.square(dimension: value),
                ),
              ),
            ],
          ),
        ),
      );
      double crossExtent() {
        final size = tester.getSize(group);
        return axis == .horizontal ? size.height : size.width;
      }

      expect(crossExtent(), 56);
      extent.value = 80;
      await tester.pump();
      expect(crossExtent(), 80);
      extent.value = 18;
      await tester.pump();
      expect(crossExtent(), 56);
    }
  });

  testWidgets('按钮组和页签都尊重子项取消的点击，键盘仍能独立提交', (tester) async {
    final calls = <int?>[];
    final nested = Div(
      event: .new(onTap: (e) => e.preventDefault()),
      child: const SizedBox.square(dimension: 24),
    );
    for (final strip in [
      ButtonGroup<int>.single(
        value: 1,
        onChanged: calls.add,
        children: [
          .new(value: 1, label: 'A'),
          .new(value: 2, label: nested),
        ],
      ),
      Tabs<int>(
        value: 1,
        onChanged: calls.add,
        tabs: [
          .new(value: 1, label: 'A'),
          .new(value: 2, label: nested),
        ],
      ),
    ]) {
      await tester.pumpWidget(host(strip));
      await tester.tap(find.byWidget(nested));
      await tester.pump();
      expect(calls, isEmpty);
      final item = find.ancestor(
        of: find.byWidget(nested),
        matching: find.byWidgetPredicate((w) => w is Div && w.focusNode != null),
      );
      tester.widget<Div>(item).focusNode!.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(calls, [2]);
      calls.clear();
    }
  });

  testWidgets('单选复用模型，方向键仅移焦并跳过禁用，空格抬起才提交，读屏操作相同', (tester) async {
    final model = ValueNotifier<String?>('a');
    addTearDown(model.dispose);
    final changes = <String?>[];
    await tester.pumpWidget(
      host(
        ButtonGroup.single(
          mandatory: true,
          children: items,
          modelValue: model,
          onChanged: changes.add,
          autofocus: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row('A')).focusNode!.hasPrimaryFocus, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(tester.widget<Div>(row('C')).focusNode!.hasPrimaryFocus, true);
    expect(model.value, 'a');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(model.value, 'a');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(changes, ['c']);
    final a = tester.widget<Div>(row('A')).semantics!;
    expect(a.properties.inMutuallyExclusiveGroup, true);
    a.properties.onTap!();
    await tester.pumpAndSettle();
    expect(changes, ['c', 'a']);
    model.value = 'c';
    await tester.pump();
    expect(tester.widget<Div>(row('C')).selected, true);
    expect(tester.widget<Div>(row('B')).semantics!.properties.onTap, isNull);
  });

  testWidgets('多选不修改初始列表，数量门禁阻止重复动作，表单重置仍走同一模型', (tester) async {
    final form = GlobalKey<FormState>();
    final data = <String, dynamic>{
      'choices': <String>['a'],
    };
    var calls = 0;
    await tester.pumpWidget(
      host(
        Form(
          key: form,
          model: data,
          child: FormItem(
            prop: 'choices',
            child: ButtonGroup<List<String>>.multi(
              onChanged: (_) => calls++,
              min: 1,
              max: 2,
              children: [
                for (final v in ['a', 'b', 'c']) .new(value: v, label: v),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.widget<Div>(row('a')).disabled, true);
    await tester.tap(row('b'));
    await tester.pumpAndSettle();
    expect(data['choices'], ['a', 'b']);
    expect(calls, 1);
    expect(tester.widget<Div>(row('c')).disabled, true);
    await tester.tapAt(tester.getCenter(row('c')));
    await tester.pumpAndSettle();
    expect(calls, 1);
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(data['choices'], ['a']);
    expect(tester.widget<Div>(row('a')).selected, true);
    expect(tester.widget<Div>(row('b')).selected, false);
  });

  testWidgets('RTL/竖向导航、Home/End，按业务值重排保留焦点，命令仅激活一次', (tester) async {
    var calls = 0;
    Widget scene(List<int> order, Axis axis, {bool block = false}) => host(
      ButtonGroup<int>(
        onChanged: (_) => calls++,
        axis: axis,
        block: block,
        autofocus: true,
        children: [for (final i in order) .new(value: i, label: '$i')],
      ),
      direction: .rtl,
    );
    await tester.pumpWidget(scene([1, 2, 3], .horizontal));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    final node = tester.widget<Div>(row('2')).focusNode!;
    expect(node.hasPrimaryFocus, true);
    await tester.pumpWidget(scene([2, 3, 1], .vertical));
    expect(tester.widget<Div>(row('2')).focusNode, same(node));
    expect(node.hasPrimaryFocus, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(tester.widget<Div>(row('3')).focusNode!.hasPrimaryFocus, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(tester.widget<Div>(row('2')).focusNode!.hasPrimaryFocus, true);
    await tester.pumpWidget(scene([2, 3, 1], .horizontal, block: true));
    expect(node.hasPrimaryFocus, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls, 1);
    await tester.pumpWidget(scene([], .vertical));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('持焦项禁用或移除后转移到可用项，旧空格序列不会执行命令', (tester) async {
    var calls = 0;
    Widget scene(List<int> values, {bool disableFirst = false}) => host(
      ButtonGroup<int>(
        onChanged: (_) => calls++,
        autofocus: true,
        children: [for (final v in values) .new(value: v, label: '$v', disabled: disableFirst && v == values.first)],
      ),
    );
    await tester.pumpWidget(scene([1, 2]));
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pumpWidget(scene([1, 2], disableFirst: true));
    await tester.pumpAndSettle();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(tester.widget<Div>(row('2')).focusNode!.hasPrimaryFocus, true);
    await tester.pumpWidget(scene([3]));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row('3')).focusNode!.hasPrimaryFocus, true);
    expect(tester.takeException(), isNull);
  });

  testWidgets('组内无可用项时结束移焦，不在补回数据后夺走外部焦点', (tester) async {
    final other = FocusNode();
    addTearDown(other.dispose);
    Widget scene(bool empty) => host(
      Column(
        children: [
          ButtonGroup<String>(children: empty ? [] : items),
          Focus(focusNode: other, child: const SizedBox.square(dimension: 32)),
        ],
      ),
    );
    await tester.pumpWidget(scene(false));
    tester.widget<Div>(row('C')).focusNode!.requestFocus();
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row('C')).focusNode!.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(scene(true));
    other.requestFocus();
    await tester.pumpAndSettle();
    expect(other.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(scene(false));
    await tester.pumpAndSettle();
    expect(other.hasPrimaryFocus, isTrue);
  });

  testWidgets('多选按不同值计数，重复项不占名额；列表与集合按原类型回写', (tester) async {
    final list = ValueNotifier<List<String>>(const ['a', 'a']);
    final set = ValueNotifier<Set<String>>(const {'a'});
    addTearDown(list.dispose);
    addTearDown(set.dispose);
    await tester.pumpWidget(host(ButtonGroup<List<String>>.multi(modelValue: list, min: 1, max: 2, children: items)));
    expect(tester.widget<Div>(row('A')).disabled, isTrue);
    expect(tester.widget<Div>(row('C')).disabled, isFalse);
    await tester.tap(row('C'));
    await tester.pump();
    expect(list.value, ['a', 'c']);
    list.value = ['a', 'a', 'c'];
    await tester.pump();
    await tester.tap(row('A'));
    expect(list.value, ['c']);

    await tester.pumpWidget(host(ButtonGroup<Set<String>>.multi(modelValue: set, children: items)));
    final state = tester.state<ButtonGroupState<Set<String>>>(find.byType(ButtonGroup<Set<String>>));
    state.activateItem(2);
    expect(set.value, {'a', 'c'});
    state.activateItem(0);
    expect(set.value, {'c'});
  });

  testWidgets('多选业务值本身是列表时按完整选项切换，不将列表误当成替换整个模型', (tester) async {
    const a = [1, 2], b = [3, 4];
    final model = ValueNotifier<List<List<int>>>([a]);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(
        ButtonGroup<List<List<int>>>.multi(
          min: 1,
          max: 2,
          modelValue: model,
          children: const [
            .new(value: a, label: 'A'),
            .new(value: b, label: 'B'),
          ],
        ),
      ),
    );
    tester.widget<Div>(row('B')).semantics!.properties.onTap!();
    await tester.pumpAndSettle();
    expect(model.value, [a, b]);
    await tester.tap(row('A'));
    await tester.pumpAndSettle();
    expect(model.value, [b]);
    expect(tester.widget<Div>(row('B')).disabled, isTrue);
  });

  testWidgets('非铺满混排只在放不下时收窄宽项，恢复后按原始尺寸排列且保留焦点', (tester) async {
    Widget scene(double width) => host(
      SizedBox(
        width: width,
        child: ButtonGroup<int>(
          itemStyle: const .new(padding: .zero, minWidth: 0, minHeight: 0),
          itemStyleBuilder: (_, index) => index == 0 ? const .new(width: 40) : null,
          autofocus: true,
          children: [
            .new(value: 0, label: 'A'),
            .new(value: 1, label: LayoutBuilder(builder: (_, _) => const SizedBox(width: 180, height: 56))),
          ],
        ),
      ),
      direction: .rtl,
    );
    final wide = find.byWidgetPredicate((w) => w is Div && w.focusNode != null && w.child is LayoutBuilder);
    await tester.pumpWidget(scene(240));
    await tester.pumpAndSettle();
    final focus = tester.widget<Div>(row('A')).focusNode!;
    expect(tester.getSize(wide).width, 180);
    await tester.pumpWidget(scene(148));
    expect(tester.getSize(row('A')).width, 40);
    expect(tester.getSize(wide).width, 108);
    expect(tester.getRect(wide).right, tester.getRect(row('A')).left);
    await tester.pumpWidget(scene(240));
    expect(tester.getSize(wide).width, 180);
    expect(focus.hasPrimaryFocus, isTrue);
  });
}
