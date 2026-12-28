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
  Style get style {
    reads.add('style');
    return super.style;
  }

  @override
  Event? get event {
    reads.add('event');
    return super.event;
  }

  @override
  Semantics get semantics {
    reads.add('semantics');
    return super.semantics;
  }
}

void main() {
  final buttonSurface = find.byType(Button);
  Widget buttons(Widget child) => Directionality(textDirection: .ltr, child: child);

  test('常量按钮复用基础布局和语义，无点击时保留原事件', () {
    const plain = Button(child: '查看');
    const event = Event(config: EventConfig(keyboardActivation: .none));
    const other = Button(event: event, child: '详情');
    const block = Button(block: true, disabled: true, onTap: _Actions.tap);
    expect(plain.style, same(other.style));
    expect(plain.style.widthFactor, 1);
    expect(plain.semantics, same(other.semantics));
    expect(plain.event, isNull);
    expect(other.event, same(event));
    expect(block.style.width, '100%');
    expect(block.semantics.properties.enabled, isFalse);
    expect(block.semantics.properties.onTap, isNull);
  });

  testWidgets('按钮首挂与换配置各派生一次样式、事件和语义', (tester) async {
    final reads = <String>[];
    for (var i = 0; i < 2; i++) {
      reads.clear();
      await tester.pumpWidget(buttons(_MeasuredButton(reads)));
      expect(reads, unorderedEquals(['style', 'event', 'semantics']));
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
    expect(button.style.width, 96);
    expect(button.event!.config!.keyboardActivation, KeyboardActivation.button);
    expect(button.semantics.properties.label, '保存');
    await tester.pumpWidget(buttons(button));
    await tester.pump();
    await tester.tap(buttonSurface);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    button.semantics.properties.onTap!();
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
    explicit.semantics.properties.onTap!();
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
      tester.widget<Div>(buttonSurface).semantics!.properties.onTap!();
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
    final semantics = tester.widget<Button>(buttonSurface).semantics.properties;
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
    final semantics = tester.widget<Div>(buttonSurface).semantics!.properties;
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
    expect(tester.widget<Div>(buttonSurface).semantics!.properties.onTap, isNull);
  });
}
