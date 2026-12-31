import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  Finder row(String label) => find.byWidgetPredicate((w) => w is Div && w.focusNode != null && w.child == label);
  Widget host(Widget child, {TextDirection direction = .ltr}) => ElTestApp(
    home: Directionality(
      textDirection: direction,
      child: Center(child: child),
    ),
  );
  final items = [
    ButtonGroupItem(value: 'a', child: 'A'),
    ButtonGroupItem(value: 'b', child: 'B', disabled: true),
    ButtonGroupItem(value: 'c', child: 'C'),
  ];

  testWidgets('按钮组采用局部样式，基础按钮不继承外观，焦点仍按项保留', (tester) async {
    const group = ButtonGroup<int>(
      items: [
        .new(value: 1, child: 'A'),
        .new(value: 2, child: 'B', style: .new(fontSize: 13)),
      ],
    );
    Widget scene(Style? theme) => host(
      Div(
        style: .new(vars: {Tokens.button: ?theme}),
        child: const Column(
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
          .new(
            minHeight: height,
            borderRadius: .all(.circular(12)),
            fontSize: 17,
            iconSize: 22,
            bgColor: .new(0xffeeeeee),
            border: .all(borderWidth: 2),
          ),
        ),
      );
      expect(tester.getSize(row('A')).height, height);
      expect(tester.getSize(find.byType(Button)).height, lessThan(height));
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
        const Div(
          style: .new(vars: {Tokens.buttonBlockHeight: 56, Tokens.button: Style(minHeight: 40, fontSize: 16)}),
          child: ButtonGroup<int>.single(
            axis: .vertical,
            block: true,
            itemStyle: .new(height: 38, fontSize: 15),
            items: [
              .new(value: 1, child: 'A'),
              .new(value: 2, child: 'B', style: .new(height: 30)),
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
              axis: axis,
              block: block,
              items: [
                ButtonGroupItem(value: 1, child: 'A', onPressed: () => calls++),
                ButtonGroupItem(
                  value: 2,
                  child: LayoutBuilder(builder: (_, _) => const SizedBox(width: 96, height: 60)),
                ),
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
            axis: axis,
            block: block,
            items: [
              ButtonGroupItem(value: 0, child: const SizedBox.square(dimension: 56)),
              ButtonGroupItem(
                value: 1,
                child: ValueListenableBuilder<double>(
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

  testWidgets('单选复用模型，方向键仅移焦并跳过禁用，空格抬起才提交，读屏操作相同', (tester) async {
    final model = ValueNotifier<String?>('a');
    addTearDown(model.dispose);
    final changes = <String?>[];
    await tester.pumpWidget(
      host(ButtonGroup.single(items: items, modelValue: model, onChanged: changes.add, autofocus: true)),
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
            child: ButtonGroup<String>.multi(
              min: 1,
              max: 2,
              items: [
                for (final v in ['a', 'b', 'c']) ButtonGroupItem(value: v, child: v, onPressed: () => calls++),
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
        axis: axis,
        block: block,
        autofocus: true,
        items: [for (final i in order) ButtonGroupItem(value: i, child: '$i', onPressed: () => calls++)],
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
        autofocus: true,
        items: [
          for (final v in values)
            ButtonGroupItem(
              value: v,
              child: '$v',
              disabled: disableFirst && v == values.first,
              onPressed: () => calls++,
            ),
        ],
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
          ButtonGroup<String>(items: empty ? [] : items),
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

  testWidgets('多选业务值本身是列表时按完整选项切换，不将列表误当成替换整个模型', (tester) async {
    const a = [1, 2], b = [3, 4];
    final model = ValueNotifier<List<List<int>>>([a]);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(
        ButtonGroup<List<int>>.multi(
          min: 1,
          max: 2,
          modelValues: model,
          items: const [
            ButtonGroupItem(value: a, child: 'A'),
            ButtonGroupItem(value: b, child: 'B'),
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
          autofocus: true,
          items: [
            ButtonGroupItem(value: 0, child: 'A', style: const Style(width: 40)),
            ButtonGroupItem(value: 1, child: LayoutBuilder(builder: (_, _) => const SizedBox(width: 180, height: 56))),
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
