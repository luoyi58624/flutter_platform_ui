import 'dart:ui' show PointerDeviceKind;

import 'package:core_widgets/style.dart' show SelectionHandleBuilder;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' hide Form, FormState;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

class _CustomComponents extends AndroidComponents {
  const _CustomComponents();

  @override
  AndroidSelectionStyle get selectionStyle => const _CustomStyle();
}

class _CustomStyle extends AndroidSelectionStyle {
  const _CustomStyle();

  @override
  SelectionHandleBuilder get handleBuilder =>
      (context, {required direction, required color, required stemLength}) =>
          (size: const Size.square(24), anchor: const Offset(12, 0), child: const SizedBox(key: Key('custom-handle')));
}

void main() {
  final editor = find.byType(AndroidInput);
  final handles = find.byKey(const ValueKey('selection-handle-visual'));
  final paint = find.descendant(of: handles, matching: find.byType(CustomPaint));
  final hit = find.ancestor(
    of: handles,
    matching: find.byWidgetPredicate((w) => w is Div && w.style?.width == 44 && w.style?.height == 44),
  );
  const message = '请检查输入内容并重新提交';

  Future<void> advance(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
  }

  for (final compact in [false, true]) {
    testWidgets('${compact ? "紧凑" : "常规"}表单报错和清除时只缩放水滴，不移动热区或重挂编辑器', (tester) async {
      final key = GlobalKey<FormState>();
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final model = <String, dynamic>{'name': 'abcdefghij'};
      Widget page({String? error}) => AndroidTestHost.build(
        SizedBox(
          width: 260,
          height: 200,
          child: Form(
            key: key,
            model: model,
            rules: const {
              'name': [RangeFormRule(min: 20, message: message)],
            },
            child: Div(
              style: .new(vars: {Tokens.formItem: FormItemThemeData(compact: compact)}),
              child: Column(
                crossAxisAlignment: .stretch,
                children: [
                  FormItem(
                    prop: 'name',
                    error: error,
                    child: AndroidInput(
                      focusNode: focus,
                      themeData: .new(compact: compact),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(page());
      final state = tester.state<InputState>(editor);
      Rect caret(int index) => state.rectAtOffset(index, global: true)!;
      await tester.tapAt(caret(4).center);
      await advance(tester);
      expect(handles, findsOneWidget);
      final mounted = tester.element(paint);
      final original = tester.getRect(paint);
      final target = tester.getRect(hit);
      expect(original.height, closeTo(26.56, .01));
      expect(target.size, const Size.square(44));

      void check({required bool error}) {
        expect(tester.state(editor), same(state));
        expect(tester.element(paint), same(mounted));
        expect(focus.hasPrimaryFocus, isTrue);
        expect(state.selection.extentOffset, 4);
        expect(tester.getRect(hit), target);
        final rect = tester.getRect(paint);
        expect(rect.height, closeTo(error ? (compact ? 12 : 14) : original.height, .01));
        expect((rect.topCenter - caret(4).bottomCenter).distance, lessThan(1));
      }

      expect(key.currentState!.validate(), isFalse);
      await advance(tester);
      check(error: true);
      await tester.pumpWidget(page(error: ''));
      await advance(tester);
      check(error: false);
      key.currentState!.clearValidate();
      await tester.pumpWidget(page(error: message));
      await advance(tester);
      check(error: true);
      // 如果跟着缩小布局，44px 热区会向上挡住光标旁的文字。
      await tester.tapAt(caret(5).center);
      await advance(tester);
      expect(state.selection.extentOffset, 5);
      Future<void> drag(Offset down, int to) async {
        final delta = caret(to).center - caret(state.selection.extentOffset).center;
        final gesture = await tester.startGesture(down);
        await gesture.moveBy(delta);
        await tester.pump();
        await gesture.up();
        await advance(tester);
        expect(state.selection.extentOffset, to);
      }

      await drag(tester.getCenter(paint), 7);
      // 视觉之外、原热区右下角的拖动仍然有效。
      await drag(tester.getCenter(hit) + const Offset(17, 14), 3);
      await tester.pumpWidget(page());
      await advance(tester);
      expect(tester.getRect(paint).height, closeTo(original.height, .01));
      expect(tester.state(editor), same(state));
      expect(focus.hasPrimaryFocus, isTrue);
    }, variant: TargetPlatformVariant.only(.android));
  }

  Widget field({AndroidComponents components = const .new()}) => AndroidTestHost.build(
    const SizedBox(
      width: 260,
      child: FormItem(
        error: message,
        child: AndroidInput(value: 'abcd efgh'),
      ),
    ),
    components: components,
  );

  testWidgets('长按选词时保留 iOS 杆柄原貌，Android 两个水滴分别绕尖端缩放', (tester) async {
    await tester.pumpWidget(field());
    final state = tester.state<InputState>(editor);
    await tester.longPressAt(state.rectAtOffset(2, global: true)!.center);
    await advance(tester);
    expect(handles, findsNWidgets(2));
    for (final i in [0, 1]) {
      final bounds = tester.getRect(handles.at(i));
      final visual = tester.getRect(paint.at(i));
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        expect(visual, bounds);
        expect(visual.width, 12);
        expect(visual.height, greaterThan(24));
      } else {
        expect(visual.height, closeTo(14, .01));
        expect(visual.top, bounds.top);
        expect(i == 0 ? visual.right : visual.left, closeTo(i == 0 ? bounds.right : bounds.left, .01));
      }
    }
  }, variant: TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

  testWidgets('调用者自定义的手柄不随错误提示缩小', (tester) async {
    await tester.pumpWidget(field(components: const _CustomComponents()));
    final state = tester.state<InputState>(editor);
    await tester.tapAt(state.rectAtOffset(2, global: true)!.center);
    await advance(tester);
    expect(tester.getRect(find.byKey(const Key('custom-handle'))).size, const Size.square(24));
  });

  testWidgets('桌面鼠标点击不展示触摸手柄，错误态输入框保持原高', (tester) async {
    await tester.pumpWidget(field());
    final state = tester.state<InputState>(editor);
    final bounds = tester.getRect(editor);
    expect(bounds.height, 44);
    final mouse = await tester.startGesture(state.rectAtOffset(2, global: true)!.center, kind: PointerDeviceKind.mouse);
    await mouse.up();
    await advance(tester);
    expect(state.selection.extentOffset, 2);
    expect(handles, findsNothing);
    expect(tester.getRect(editor), bounds);
  }, variant: TargetPlatformVariant.only(.windows));
}
