import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div, DivElement;
// ignore: implementation_imports
import 'package:core_widgets/src/widgets/base.dart' show EmptyWidget;
import 'package:docs/examples/div/performance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:core_widgets/cores.dart' as core show Text;
import 'package:flutter/widgets.dart';

void main() {
  final samples = find.byKey(const ValueKey('mount-samples'));
  final report = find.byKey(const ValueKey('mount-results'));
  final command = find.byWidgetPredicate(
    (w) => w is Button && w.child == '开始测试',
  );
  Finder sample(Type type) =>
      find.descendant(of: samples, matching: find.byType(type));
  Finder cell(Pattern pattern) => find.descendant(
    of: report,
    matching: find.byWidgetPredicate(
      (w) =>
          w is core.Text &&
          (pattern is String
              ? w.data == pattern
              : w.data.toString().contains(pattern)),
    ),
  );
  final result = cell(RegExp(r'^\d+\.\d{3} ms$'));
  final empty = find.byWidget(EmptyWidget.instance);

  // 挂载 100 个 Element 不代表创建了 100 个 Widget。按身份检查，避免等值干扰。
  List<T> rows<T extends Widget>(WidgetTester tester) {
    final children = tester.widget<Column>(sample(Column)).children;
    expect(children, hasLength(100));
    expect(Set<Widget>.identity()..addAll(children), hasLength(100));
    return children.cast<T>();
  }

  List<Div> divRows(WidgetTester tester) {
    final divs = rows<Div>(tester);
    final styles = Set<Object>.identity()..addAll(divs.map((d) => d.style!));
    expect(styles, hasLength(100));
    return divs;
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const .new(textScaler: .linear(1.1)),
        child: Directionality(
          textDirection: .ltr,
          child: const Center(
            child: SizedBox(
              width: 280,
              height: 208,
              child: PerformanceExample(),
            ),
          ),
        ),
      ),
    );
  }

  // 沿用同一轮的两个挂载帧，核对按钮外观和布局，不预先构建样本。
  Future<void> checkButtons(WidgetTester tester) async {
    final labels = sample(Text);
    final divs = sample(Div);
    expect(empty, findsOneWidget);
    expect(divs, findsNothing);

    await tester.pump();
    expect(empty, findsNothing);
    expect(labels, findsNWidgets(100));
    expect(divs, findsNothing);
    final buttons = rows<SizedBox>(tester);
    final titles = tester.widgetList<Text>(labels).map((t) => t.data).toList();
    expect(titles.toSet(), hasLength(100));
    final colors = buttons.map(
      (b) => ((b.child as DecoratedBox).decoration as BoxDecoration).color,
    );
    expect(colors.toSet().length, greaterThan(1));
    final label = tester.element(labels.first);
    final text = label.widget as Text;
    // 只检查样本行本身，不把预览容器或「开始测试」按钮计入对照。
    final layers = <Type>[];
    label.visitAncestorElements((element) {
      if (element.widget is Column) return false;
      layers.add(element.widget.runtimeType);
      return true;
    });
    expect(layers, [Center, Padding, DecoratedBox, SizedBox]);
    final box = label.findAncestorWidgetOfExactType<SizedBox>()!;
    final padding = label.findAncestorWidgetOfExactType<Padding>()!.padding;
    final decoration =
        label.findAncestorWidgetOfExactType<DecoratedBox>()!.decoration
            as BoxDecoration;
    final bounds = tester.getRect(find.byWidget(box).first);
    expect(bounds.size, const Size(112, 44));
    expect(tester.getCenter(labels.first), bounds.center);

    await tester.pump();
    expect(empty, findsOneWidget);
    expect(labels, findsNothing);
    expect(divs, findsNothing);

    await tester.pump();
    expect(empty, findsNothing);
    expect(divs, findsNWidgets(100));
    final divButtons = divRows(tester);
    expect(divButtons.map((d) => d.child), orderedEquals(titles));
    expect(divButtons.map((d) => d.style!.bgColor), orderedEquals(colors));
    final div = tester.element<DivElement>(divs.first);
    final style = div.currentStyle;
    expect(div.widget.child, text.data);
    expect(div.widget.event, isNull);
    expect(div.widget.semantics, isNull);
    expect(div.focusNode, isNull);
    expect(tester.getRect(divs.first), bounds);
    expect(style.box.alignment, Alignment.center);
    expect(style.box.padding, padding);
    expect(style.box.borderRadius, decoration.borderRadius);
    expect(style.box.bgColor, decoration.color);
    expect(style.textStyle.color, text.style!.color);
    expect(style.textStyle.fontSize, text.style!.fontSize);
    expect(style.textStyle.fontWeight, text.style!.fontWeight);
    expect(style.textStyle.height, text.style!.height);
    expect(style.maxLines, text.maxLines);
    expect(result, findsNothing);

    await tester.pump();
    expect(divs, findsNothing);
  }

  testWidgets('打开和重建时不测量，点击后依次挂载八项，项间留一帧空占位', (tester) async {
    await open(tester);
    tester.element(find.byType(PerformanceExample)).markNeedsBuild();
    await tester.pumpAndSettle();
    expect(command, findsOneWidget);
    final table = tester.element(report);
    final host = tester.element<DivElement>(samples);
    expect(cell('—'), findsNWidgets(12));
    expect(cell('Div'), findsOneWidget);
    expect(cell('Button').hitTestable(), findsOneWidget);
    expect(sample(Div), findsNothing);
    expect(sample(Text), findsNothing);
    expect(result, findsNothing);
    await tester.tap(command);
    await tester.pump();
    expect(tester.element(report), same(table));
    for (final scene in ['SizedBox', 'ColoredBox', 'Text']) {
      expect(cell(scene), findsOneWidget);
      expect(empty, findsOneWidget);
      expect(sample(Div), findsNothing);

      await tester.pump();
      expect(empty, findsNothing);
      final flutter = rows<Widget>(tester);
      expect(
        sample(ColoredBox),
        scene == 'ColoredBox' ? findsNWidgets(100) : findsNothing,
      );

      await tester.pump();
      expect(empty, findsOneWidget);
      expect(sample(Column), findsNothing);

      await tester.pump();
      expect(empty, findsNothing);
      final divs = divRows(tester);
      expect(tester.element(report), same(table));
      final element = tester.element<DivElement>(sample(Div).first);
      expect(element.findAncestorWidgetOfExactType<Div>(), same(host.widget));
      if (scene == 'Text') {
        expect(MediaQuery.textScalerOf(element), TextScaler.noScaling);
        final texts = flutter.cast<Text>();
        expect(texts.map((t) => t.data).toSet(), hasLength(100));
        expect(
          divs.map((d) => (d.child, d.style!.color)),
          orderedEquals(texts.map((t) => (t.data, t.style!.color))),
        );
      } else {
        final boxes = flutter.cast<SizedBox>();
        expect(boxes.map((b) => b.width).toSet().length, greaterThan(1));
        expect(
          divs.map((d) => (d.style!.width, d.style!.height, d.style!.bgColor)),
          orderedEquals(
            boxes.map(
              (b) => (b.width, b.height, (b.child as ColoredBox?)?.color),
            ),
          ),
        );
      }
      expect(result, findsNothing);
      await tester.pump();
    }
    expect(sample(Div), findsNothing);
    await checkButtons(tester);
    expect(tester.element(samples), same(host));
    expect(tester.element(report), same(table));
    expect(command, findsOneWidget);
    expect(result, findsNWidgets(8));
    final comparisons = cell(RegExp(r'^[+-]?\d+\.\d%$'));
    expect(comparisons, findsNWidgets(4));
    // 直接读本轮表格，不另起一条计时路径，也不把 Debug/JIT 耗时用作断言。
    final times = tester
        .widgetList<core.Text>(result)
        .map((text) => text.data)
        .toList();
    final changes = tester
        .widgetList<core.Text>(comparisons)
        .map((text) => text.data)
        .toList();
    debugPrint(
      '100 行首挂相对 Flutter：SizedBox ${changes[0]}，ColoredBox ${changes[1]}，Text ${changes[2]}，'
      'Button ${changes[3]}（Flutter ${times[6]}，Div ${times[7]}）',
    );
  });

  testWidgets('重建保留原有结果，复测时重新生成数据和样式', (tester) async {
    Future<List<Div>> startRound() async {
      await tester.tap(command);
      await tester.pump();
      expect(empty, findsOneWidget);
      await tester.pump();
      expect(sample(SizedBox), findsNWidgets(100));
      await tester.pump();
      expect(empty, findsOneWidget);
      await tester.pump();
      return divRows(tester);
    }

    await open(tester);
    final first = await startRound();
    await tester.pumpAndSettle();
    final before = tester
        .widgetList<core.Text>(result)
        .map((text) => text.data)
        .toList();
    expect(before, hasLength(8));

    tester.element(find.byType(PerformanceExample)).markNeedsBuild();
    await tester.pump();
    expect(
      tester.widgetList<core.Text>(result).map((text) => text.data),
      orderedEquals(before),
    );
    expect(tester.binding.hasScheduledFrame, isFalse);

    final second = await startRound();
    final styles = Set<Object>.identity()
      ..addAll(first.map((d) => d.style!))
      ..addAll(second.map((d) => d.style!));
    expect(styles, hasLength(200));
    expect(second.first.style!.width, isNot(first.first.style!.width));
    expect(
      tester.widgetList<core.Text>(result).map((text) => text.data),
      orderedEquals(before),
    );
    await tester.pumpAndSettle();
    expect(result, findsNWidgets(8));
  });

  testWidgets('运行中关闭预览会停止后续挂载', (tester) async {
    await open(tester);
    await tester.tap(command);
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
