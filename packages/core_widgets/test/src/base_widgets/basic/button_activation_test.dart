import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/layout.dart';

/// 静态方法可用于常量声明，记录各激活路径实际调用的回调。
class _Actions {
  static final calls = <String>[];

  static void tap(TapEventDetails _) => calls.add('tap');
  static void explicit(TapEventDetails _) => calls.add('event');
}

/// 统计框架读取声明的次数，不依赖 getter 是否返回同一对象。
class _MeasuredButton extends Button {
  const _MeasuredButton(this.reads) : super(onTap: _Actions.tap, style: const .new(width: 96), child: '保存');

  final List<String> reads;

  @override
  Style? get style {
    reads.add('style');
    return super.style;
  }

  @override
  Event? get event {
    reads.add('event');
    return super.event;
  }
}

void main() {
  final buttonSurface = find.byType(Button);
  Widget buttons(Widget child) => Directionality(textDirection: .ltr, child: child);

  testWidgets('Widget 保留原始声明，Element 补齐布局并复用无点击的语义', (tester) async {
    const plain = Button(child: '查看');
    const event = Event(config: EventConfig(keyboardActivation: .none));
    const other = Button(event: event, child: '详情');
    const block = Button(block: true, disabled: true, onTap: _Actions.tap);
    expect(plain.style, isNull);
    expect(plain.semantics, isNull);
    expect(plain.event, isNull);
    expect(other.event, same(event));
    await tester.pumpWidget(buttons(const Column(children: [plain, other, block])));
    final [first, second, last] = tester.renderObjectList<RenderDiv>(buttonSurface).toList();
    expect(first.committedResolvedStyle.box.widthFactor, 1);
    expect(first.semantics, same(second.semantics));
    expect(last.size.width, tester.getSize(find.byType(Column)).width);
    expect(last.semantics!.properties.enabled, isFalse);
    expect(last.semantics!.properties.onTap, isNull);
  });

  testWidgets('受控选中态同步样式和读屏，点击不自行切换，也不声明展开状态', (tester) async {
    const base = Color(0xffeeeeee);
    const active = Color(0xff2861dd);
    var taps = 0;
    Widget scene(bool? selected, {bool disabled = false}) => buttons(
      Center(
        child: Button(
          selected: selected,
          disabled: disabled,
          style: const .new(
            bgColor: base,
            onSelected: .new(bgColor: active),
          ),
          onTap: (_) => taps++,
          child: '加粗',
        ),
      ),
    );

    for (final selected in <bool?>[null, false, true, null]) {
      await tester.pumpWidget(scene(selected));
      final button = tester.element<ButtonElement>(buttonSurface);
      expect(button.selected, selected == true);
      expect(button.currentStyle.box.bgColor, selected == true ? active : base);
      final flags = tester.getSemantics(buttonSurface).getSemanticsData().flagsCollection;
      expect(flags.isSelected.toBoolOrNull(), selected);
      expect(flags.isExpanded.toBoolOrNull(), isNull);
      await tester.tap(buttonSurface);
      await tester.pumpAndSettle();
      expect(button.selected, selected == true);
    }
    expect(taps, 4);

    await tester.pumpWidget(scene(true, disabled: true));
    final props = tester.renderObject<RenderDiv>(buttonSurface).semantics!.properties;
    expect(props.selected, isTrue);
    expect(props.enabled, isFalse);
    expect(props.onTap, isNull);
  });

  testWidgets('常量按钮原地响应预设的新增、更新和移除，预设不混入内置外观', (tester) async {
    const button = Button(child: SizedBox(width: 24, height: 12));
    Widget scene(ButtonThemeData? data) => buttons(
      Div(
        style: .new(vars: {Tokens.button: ?data}),
        child: const Center(child: button),
      ),
    );
    await tester.pumpWidget(scene(null));
    final element = tester.element<ButtonElement>(buttonSurface);
    expect(tester.getSize(buttonSurface), const Size(52, 36));
    for (final height in [36.0, 48.0]) {
      await tester.pumpWidget(scene(.new(height: height, rounded: 8, iconSize: 18, fontSize: 17)));
      expect(tester.element(buttonSurface), same(element));
      expect(tester.getSize(buttonSurface).height, height);
      final style = element.currentStyle;
      expect(style.box.borderRadius, BorderRadius.circular(8));
      expect(style.box.padding, isNull);
      expect(style.box.bgColor, isNull);
      expect(style.inheritedBox.iconSize, 18);
      expect(style.textStyle.fontSize, 17);
    }
    await tester.pumpWidget(scene(null));
    expect(tester.element(buttonSurface), same(element));
    expect(tester.getSize(buttonSurface), const Size(52, 36));
    expect(element.currentStyle.box.borderRadius, BorderRadius.circular(7));
  });

  testWidgets('按钮只消费上层主题，自身变量传给后代，显式样式优先', (tester) async {
    const label = Div(child: '正文');
    const theme = ButtonThemeData(
      height: 50,
      blockHeight: 60,
      rounded: 12,
      iconSize: 22,
      bgColor: .new(0xffeeeeee),
      borderWidth: 3,
      borderColor: .new(0xff006b79),
    );
    await tester.pumpWidget(
      buttons(
        const Div(
          style: .new(vars: {Tokens.button: theme}),
          child: Column(
            mainAxisSize: .min,
            children: [
              Button(block: true, child: '预设'),
              Button(
                block: true,
                style: .new(vars: {Tokens.button: ButtonThemeData(rounded: 0)}),
                child: label,
              ),
              Button(
                style: .new(height: 24, borderRadius: .all(.circular(3)), bgColor: .new(0xff112233), border: .all()),
              ),
            ],
          ),
        ),
      ),
    );
    final first = tester.element<ButtonElement>(buttonSurface.first).currentStyle;
    final local = tester.element<ButtonElement>(buttonSurface.at(1)).currentStyle;
    final last = tester.element<ButtonElement>(buttonSurface.last).currentStyle;
    expect(tester.getSize(buttonSurface.first).height, 60);
    expect(first.box.borderRadius, BorderRadius.circular(12));
    expect(first.box.bgColor, theme.bgColor);
    expect(first.box.border!.borderTop.borderWidth, 3);
    expect(first.box.border!.borderTop.borderColor, theme.borderColor);
    expect(local.box.borderRadius, isNull);
    expect(local.box.bgColor, isNull);
    expect(local.box.border, isNull);
    expect(local.inheritedBox.iconSize, isNot(22));
    expect(tester.getSize(buttonSurface.at(1)).height, lessThan(60));
    expect(Div.of(tester.element(find.byWidget(label))).getVar<ButtonThemeData>(Tokens.button)?.rounded, 0);
    expect(first.inheritedBox.iconSize, 22);
    expect(tester.getSize(buttonSurface.last).height, 24);
    expect(last.box.borderRadius, BorderRadius.circular(3));
    expect(last.box.bgColor, const Color(0xff112233));
    expect(last.box.border, const Border.all());
  });

  test('主题只传边色时默认 1 像素，显式零宽可清除描边', () {
    const theme = ButtonThemeData(borderColor: .new(0xff123456));
    expect(theme.border!.borderTop.borderWidth, 1);
    expect(theme.merge(const .new(borderWidth: 0)).border, isNull);
    expect(theme.copyWith(borderColor: null).border, isNull);
  });

  testWidgets('显式样式的按钮不订阅外层预设，换主题时复用事件与读屏回调', (tester) async {
    final reads = <String>[];
    for (var i = 0; i < 2; i++) {
      final button = _MeasuredButton(reads);
      Widget scene(double height) => buttons(
        Div(
          style: .new(vars: {Tokens.button: ButtonThemeData(height: height)}),
          child: Center(child: button),
        ),
      );
      reads.clear();
      await tester.pumpWidget(scene(36));
      expect(reads, unorderedEquals(['style', 'event']));
      final box = tester.renderObject<RenderDiv>(find.byWidget(button));
      final semantics = box.semantics;
      final size = box.size;
      reads.clear();
      await tester.pumpWidget(scene(48));
      expect(box.size, size);
      expect(reads, isEmpty);
      expect(box.semantics, same(semantics));
    }
  });

  testWidgets('常量按钮的静态回调和显式事件分别响应点击、键盘和读屏', (tester) async {
    addTearDown(_Actions.calls.clear);
    const button = Button(
      autofocus: true,
      block: true,
      style: Style(width: 96),
      semanticLabel: '保存',
      onTap: _Actions.tap,
      child: '保存',
    );
    expect(button.style!.width, 96);
    expect(button.event, isNull);
    await tester.pumpWidget(buttons(button));
    await tester.pump();
    final box = tester.renderObject<RenderDiv>(buttonSurface);
    expect(box.semantics!.properties.label, '保存');
    await tester.tap(buttonSurface);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    box.semantics!.properties.onTap!();
    expect(_Actions.calls, ['tap', 'tap', 'tap']);

    const explicit = Button(
      autofocus: true,
      event: Event(
        config: EventConfig(keyboardActivation: .space),
        onTap: _Actions.explicit,
      ),
      onTap: _Actions.tap,
      child: '确认',
    );
    await tester.pumpWidget(buttons(explicit));
    await tester.pump();
    await tester.tap(buttonSurface);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(_Actions.calls, ['tap', 'tap', 'tap', 'event']);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    box.semantics!.properties.onTap!();
    expect(_Actions.calls, ['tap', 'tap', 'tap', 'event', 'event', 'event']);
  });

  testWidgets('指针、键盘和读屏统一使用 event.onTap，缺省才使用简写', (tester) async {
    final calls = <String>[];
    for (final explicit in [true, false]) {
      await tester.pumpWidget(
        buttons(
          Button(
            autofocus: true,
            event: Event(onTap: explicit ? (_) => calls.add('event') : null),
            onTap: (_) => calls.add('tap'),
            child: '执行',
          ),
        ),
      );
      await tester.pump();
      await tester.tap(buttonSurface);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      tester.renderObject<RenderDiv>(buttonSurface).semantics!.properties.onTap!();
      expect(calls, List.filled(4, explicit ? 'event' : 'tap'));
      calls.clear();
    }
  });

  testWidgets('祖先阻止 Enter 的默认点击时，按钮不会提前触发', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      buttons(
        Div(
          event: Event(onKeyDown: (e) => e.preventDefault()),
          child: Button(autofocus: true, onTap: (_) => calls++, child: '执行'),
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(calls, 0);
    await tester.tap(buttonSurface);
    expect(calls, 1);
  });

  testWidgets('禁用期间保留正文，不响应点击或读屏激活，恢复后可再次点击', (tester) async {
    var calls = 0;
    const label = TestBox(width: 28, height: 16);
    Future<void> show({bool disabled = false}) => tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Button(disabled: disabled, onTap: (_) => calls++, child: label),
      ),
    );
    await show();
    final element = tester.element(find.byWidget(label));
    await tester.tap(buttonSurface);
    await show(disabled: true);
    final semantics = tester.renderObject<RenderDiv>(buttonSurface).semantics!.properties;
    expect(semantics.button, isTrue);
    expect(semantics.enabled, isFalse);
    expect(semantics.onTap, isNull);
    expect(tester.element(find.byWidget(label)), same(element));
    await tester.tap(buttonSurface);
    expect(calls, 1);
    await show();
    expect(tester.element(find.byWidget(label)), same(element));
    await tester.tap(buttonSurface);
    expect(calls, 2);
  });

  testWidgets('切换样式时保留图标正文、焦点与语义，激活使用最新回调', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final calls = <int>[];
    const icon = IconData(0xe001);
    Future<void> show(int value, {bool disabled = false}) => tester.pumpWidget(
      buttons(
        Center(
          child: Button(
            style: Style(minHeight: value.isOdd ? 24 : 44),
            semanticLabel: '展开',
            focusNode: node,
            autofocus: true,
            disabled: disabled,
            onTap: (_) => calls.add(value),
            child: icon,
          ),
        ),
      ),
    );
    await show(1);
    await tester.pump();
    expect(tester.widget<Button>(buttonSurface).child, icon);
    expect(tester.getSize(buttonSurface).height, 24);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await show(2);
    expect(node.hasPrimaryFocus, isTrue);
    expect(tester.widget<Button>(buttonSurface).child, icon);
    expect(tester.getSize(buttonSurface).height, 44);
    final semantics = tester.renderObject<RenderDiv>(buttonSurface).semantics!.properties;
    expect(semantics.label, '展开');
    expect(semantics.enabled, isTrue);
    semantics.onTap!();
    await show(3);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await show(4);
    await tester.tap(buttonSurface);
    await show(5, disabled: true);
    await tester.tap(buttonSurface);
    expect(calls, [1, 2, 3, 4]);
    expect(node.canRequestFocus, isFalse);
    expect(tester.renderObject<RenderDiv>(buttonSurface).semantics!.properties.onTap, isNull);
  });
}
