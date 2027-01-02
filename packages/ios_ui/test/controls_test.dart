import 'dart:async';

import 'package:core_widgets/cores.dart' show Div, RenderDiv;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';
import 'package:ios_ui/src/components/skin/thumb/index.dart' show ControlThumb;

void main() {
  Widget host(
    Widget child, {
    IosVersion version = .ios26,
    bool reduce = false,
    bool contrast = false,
    TextDirection direction = .ltr,
  }) {
    Components.instance = IosComponents(version: version);
    return MediaQuery(
      data: .new(disableAnimations: reduce, highContrast: contrast),
      child: Directionality(
        textDirection: direction,
        child: App(child: Center(child: child)),
      ),
    );
  }

  final toggle = find.byType(Switch);
  final thumb = find.byType(ControlThumb);
  final spinner = find.byType(IosActivityIndicator);

  testWidgets('开关在两个预设之间保留值，横拖取消不提交，反向布局时反转行程', (tester) async {
    final calls = <bool>[];
    final control = Switch(onChanged: calls.add, semanticLabel: '通知');
    await tester.pumpWidget(host(control, version: .ios18));
    expect(tester.getSize(toggle), const Size(51, 44));
    expect(tester.getSize(thumb), const Size.square(27));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(calls, [true]);

    await tester.pumpWidget(host(control));
    expect(tester.getSize(toggle), const Size(64, 44));
    expect(tester.getSize(thumb), const Size(38, 24));
    final center = tester.getCenter(toggle);
    expect(tester.getCenter(thumb).dx, greaterThan(center.dx));
    final drag = await tester.startGesture(center);
    await drag.moveBy(const .new(-18, 0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(thumb).dx, lessThan(center.dx));
    expect(tester.renderObject<RenderDiv>(thumb).committedResolvedStyle.box.backdropFilter, isNotNull);
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(tester.getCenter(thumb).dx, greaterThan(center.dx));
    expect(calls, [true]);

    await tester.pumpWidget(host(control, direction: .rtl));
    expect(tester.getCenter(thumb).dx, lessThan(center.dx));
    await tester.drag(toggle, const .new(24, 0));
    await tester.pumpAndSettle();
    expect(calls, [true, false]);
  });

  testWidgets('开关异步确认期间显示进度且仅提交一次，禁用后不再响应', (tester) async {
    final model = ValueNotifier(false);
    addTearDown(model.dispose);
    final pending = Completer<void>();
    var calls = 0;
    await tester.pumpWidget(
      host(
        Switch(
          modelValue: model,
          onChanged: (_) {
            calls++;
            return pending.future;
          },
        ),
      ),
    );
    await tester.tap(toggle);
    await tester.pump();
    expect(spinner, findsOneWidget);
    expect(model.value, isFalse);
    await tester.tap(toggle);
    expect(calls, 1);
    pending.complete();
    await tester.pumpAndSettle();
    expect(model.value, isTrue);
    expect(spinner, findsNothing);
    await tester.pumpWidget(host(Switch(modelValue: model, disabled: true)));
    await tester.tap(toggle, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(model.value, isTrue);
  });

  testWidgets('自绘复选框和区间滑块不继承 iOS 标记尺寸或玻璃端点', (tester) async {
    for (final version in IosVersion.values) {
      final box = Checkbox.rawToggle(builder: (_, _) => const SizedBox.square(dimension: 15));
      final range = Slider<List<double>>.rawRange(
        style: const .new(width: 180),
        builder: (_, _) => const .new(thumbSize: 16),
      );
      await tester.pumpWidget(
        host(
          Column(mainAxisSize: .min, children: [box, range]),
          version: version,
        ),
      );
      expect(tester.getSize(find.byWidget(box)), const Size.square(15));
      expect(tester.getSize(find.byWidget(range)), const Size(180, 16));
      expect(thumb, findsNothing);
    }
  });

  testWidgets('滑块按步长调节，保留焦点与外部模型，禁用后忽略点击', (tester) async {
    final focus = FocusNode();
    final model = ValueNotifier(40.0);
    addTearDown(focus.dispose);
    addTearDown(model.dispose);
    final changes = <double>[];
    Widget slider({bool disabled = false}) => SizedBox(
      width: 240,
      child: Slider<double>(
        modelValue: model,
        focusNode: focus,
        disabled: disabled,
        max: 100,
        step: 10,
        onChanged: changes.add,
        valueLabelFormat: (value, _) => '${value.round()}%',
      ),
    );
    await tester.pumpWidget(host(slider(), version: .ios18));
    expect(tester.getSize(thumb), const Size.square(28));
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(changes, [50.0]);
    await tester.pumpWidget(host(slider()));
    expect(tester.getSize(thumb), const Size(38, 24));
    expect(focus.hasPrimaryFocus, isTrue);
    final sliderFinder = find.byType(Slider<double>);
    expect(tester.renderObject<RenderDiv>(sliderFinder).semantics!.properties.value, '50%');
    final drag = await tester.startGesture(tester.getCenter(thumb));
    await drag.moveBy(const .new(70, 0));
    await tester.pumpAndSettle();
    final pressed = tester.renderObject<RenderDiv>(thumb).committedResolvedStyle.box;
    expect(pressed.backdropFilter, isNotNull);
    expect(pressed.transform, isNotNull);
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.renderObject<RenderDiv>(thumb).committedResolvedStyle.box.backdropFilter, isNull);
    expect(model.value, greaterThan(50));
    expect(model.value % 10, 0);
    final saved = model.value;
    await tester.pumpWidget(host(slider(disabled: true)));
    await tester.tap(sliderFinder, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(model.value, saved);
  });

  testWidgets('分段选择跳过禁用项，移动焦点不先提交，切换外观保留单选', (tester) async {
    final calls = <int?>[];
    final control = SizedBox(
      width: 240,
      child: ButtonGroup<int>.single(
        block: true,
        value: 1,
        onChanged: calls.add,
        autofocus: true,
        children: const [
          .new(value: 1, label: '日'),
          .new(value: 2, label: '周', disabled: true),
          .new(value: 3, label: '月'),
        ],
      ),
    );
    Finder item(String label) => find.byWidgetPredicate((w) => w is Div && w.child == label);
    await tester.pumpWidget(host(control));
    await tester.pumpAndSettle();
    expect(tester.getSize(item('日')).width, tester.getSize(item('月')).width);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(calls, [3]);
    await tester.pumpWidget(host(control, version: .ios18));
    expect(tester.widget<Div>(item('月')).selected, isTrue);
    await tester.tap(item('月'));
    await tester.tap(item('周'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(calls, [3]);
    await tester.tap(item('日'));
    await tester.pumpAndSettle();
    expect(calls, [3, 1]);
  });

  testWidgets('高对比度不折射；减少动画时不缩放，进度指示器停表但保留语义和尺寸', (tester) async {
    await tester.pumpWidget(host(const Switch(), contrast: true, reduce: true));
    final press = await tester.startGesture(tester.getCenter(toggle));
    await tester.pumpAndSettle();
    final box = tester.renderObject<RenderDiv>(thumb).committedResolvedStyle.box;
    expect(box.backdropFilter, isNull);
    expect(box.transform, isNull);
    await press.cancel();

    const progress = IosActivityIndicator(radius: 12, semanticLabel: '同步中');
    await tester.pumpWidget(host(progress));
    await tester.pump(const .new(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpWidget(host(progress, reduce: true));
    await tester.pumpAndSettle();
    expect(tester.getSize(spinner), const Size.square(24));
    expect(tester.renderObject<RenderDiv>(spinner).semantics!.properties.label, '同步中');
    await tester.pumpWidget(host(const IosActivityIndicator(animating: false)));
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
