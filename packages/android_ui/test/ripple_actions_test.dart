import 'dart:ui' as ui;

import 'package:core_widgets/cores.dart' show DivElement;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/ripple_frame.dart';

void main() {
  final desktop = TargetPlatformVariant({TargetPlatform.windows});
  final host = RippleFrame.host;
  final capture = RippleFrame.capture;

  Finder close(String label) =>
      find.byElementPredicate((e) => e is DivElement && e.renderObject.semantics?.properties.label == label);
  Finder action(String label) => find.byWidgetPredicate((w) => w is IconButton && w.tooltip == label);

  // 在圆周内侧的上下左右验证真实着色，在外接方形四角排除方形背景或截断。
  // 按下状态与悬停帧对比，不能用悬停本身掩盖被裁掉的波纹。
  void checkRound(
    RippleFrame before,
    RippleFrame after,
    Offset center,
    double probe, {
    required String stage,
    required Matcher? inside,
  }) {
    int difference(Offset shift) => before.difference(after, center + shift);

    for (final sign in [-1, 1]) {
      if (inside != null) {
        for (final delta in [Offset(sign * probe, 0), Offset(0, sign * probe)]) {
          expect(difference(delta), inside, reason: '$stage：圆内 $delta 被裁掉');
        }
      }
      for (final side in [-1, 1]) {
        final delta = Offset(sign * probe, side * probe);
        expect(difference(delta), lessThanOrEqualTo(1), reason: '$stage：圆外 $delta 出现方角');
      }
    }
  }

  Future<void> exercise(
    WidgetTester tester,
    Finder target, {
    required double probe,
    double? hover,
    bool disabled = false,
  }) async {
    final center = tester.getCenter(target);
    final before = await capture(tester);
    final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(2, 2));
    await mouse.moveTo(center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final over = await capture(tester);

    await mouse.down(center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final held = await capture(tester);
    await mouse.up();
    await mouse.removePointer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // 未指定悬停半径时只检查四角，禁用按钮应当始终保持原色。
    final hoverChange = disabled
        ? isZero
        : hover == null
        ? null
        : greaterThanOrEqualTo(4);
    checkRound(before, over, center, hover ?? probe, stage: '悬停', inside: hoverChange);
    checkRound(over, held, center, probe, stage: '长按', inside: disabled ? isZero : greaterThanOrEqualTo(15));
  }

  testWidgets('紧凑图标的 20px 内容盒不能截掉允许外溢的 64px 波纹', (tester) async {
    await tester.pumpWidget(
      host(
        Div(
          style: const Style(vars: {Tokens.removeHitPadding: true}),
          child: IconButton(icon: const SizedBox.square(dimension: 20), onTap: (_) {}),
        ),
      ),
    );
    final action = find.byType(IconButton);
    expect(tester.getSize(action), const Size.square(20));
    await exercise(tester, action, probe: 28, hover: 8);
  }, variant: desktop);

  testWidgets('宿主显式圆角裁剪仍对固定半径、普通按钮和卡片生效', (tester) async {
    final style = Style(width: 48, height: 48, borderRadius: BorderRadius.circular(24), clipBehavior: .antiAlias);
    for (final action in [
      IconButton(icon: const SizedBox.square(dimension: 20), style: style, onTap: (_) {}),
      Button(style: style, variant: .flat, onTap: (_) {}, child: ''),
      Card(
        style: const Style(vars: {Tokens.card: AndroidCardThemeData(variant: .flat)}).merge(style),
        event: .new(onTap: (_) {}),
        child: const SizedBox.shrink(),
      ),
    ]) {
      await tester.pumpWidget(host(action));
      await tester.pumpAndSettle();
      final target = find.byWidget(action);
      expect(tester.getSize(target), const Size.square(48));
      await exercise(tester, target, probe: 20);
    }
  }, variant: desktop);

  testWidgets('标签删除：32px 圆内扩散不留方角，按下和释放都不误触胶囊主体', (tester) async {
    var removed = 0;
    var pressed = 0;
    await tester.pumpWidget(
      host(
        Tag(
          label: 'Favorite',
          closable: true,
          style: .new(vars: {Tokens.tag: AndroidTagThemeData(closeSemanticLabel: '删除收藏')}),
          onClose: () => removed++,
          onPressed: () => pressed++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(close('删除收藏')), const Size.square(48));
    await exercise(tester, close('删除收藏'), probe: 13, hover: 13);
    expect((removed, pressed), (1, 0));
  }, variant: desktop);

  testWidgets('消息关闭：48px 圆形悬停与 40px 波纹独立，不裁到 20px 字形盒', (tester) async {
    var dismissed = 0;
    await tester.pumpWidget(host(AndroidMessage(message: 'Saved', showClose: true, onClose: () => dismissed++)));
    await tester.pumpAndSettle();
    expect(tester.getSize(close('关闭消息')), const Size.square(48));
    await exercise(tester, close('关闭消息'), probe: 17, hover: 20);
    expect(dismissed, 1);
  }, variant: desktop);

  testWidgets('消息未提供关闭动作时，悬停和按压都不留下反馈色', (tester) async {
    await tester.pumpWidget(host(const AndroidMessage(message: 'Saved', showClose: true)));
    await tester.pumpAndSettle();
    await exercise(tester, close('关闭消息'), probe: 17, hover: 20, disabled: true);
  }, variant: desktop);

  testWidgets('输入框清空：悬停只在热区内，圆波纹穿过热区四边，不触发正文', (tester) async {
    final focus = FocusNode();
    final value = ValueNotifier('Hello');
    addTearDown(focus.dispose);
    addTearDown(value.dispose);
    var pressed = 0;
    await tester.pumpWidget(
      host(
        Input(
          modelValue: value,
          focusNode: focus,
          themeData: AndroidInputThemeData(clearable: true),
          onPressed: (_) => pressed++,
        ),
      ),
    );
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(tester.getSize(action('清除')).width, 48);
    // 避开输入框边缘变色的焦点描边。悬停取内侧 18，波纹取热区外的 28。
    await exercise(tester, action('清除'), probe: 28, hover: 18);
    expect((value.value, pressed, focus.hasPrimaryFocus), ('', 0, true));
  }, variant: desktop);

  for (final block in [false, true]) {
    testWidgets('数字步进：圆形悬停和波纹同心，释放后只增加一次 block=$block', (tester) async {
      final values = <num?>[];
      await tester.pumpWidget(
        host(
          InputNumber(
            themeData: AndroidInputThemeData(block: block),
            value: 2,
            min: 1,
            max: 3,
            onChanged: values.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final plus = action('增加');
      // 距顶边 4px 检查圆内和四角，避开输入框本身的悬停描边。按压仍检查热区外的波纹。
      await exercise(tester, plus, probe: 28, hover: tester.getSize(plus).height / 2 - 4);
      expect(values, [3]);
    }, variant: desktop);
  }
}
