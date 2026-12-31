import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show SingleChildScrollView;
import 'package:android_ui/src/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final origin = GlobalKey();
  Finder button(String label) => find.byWidgetPredicate((w) => w is Button && w.child == label);

  Future<BuildContext> mount(WidgetTester tester, {TextDirection direction = .ltr}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(360, 720);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(AndroidTestHost.build(SizedBox.expand(key: origin), direction: direction));
    return origin.currentContext!;
  }

  testWidgets('确认加载时互斥禁用、防重复及阻止用户关闭，完成后返回 true', (tester) async {
    final context = await mount(tester);
    var calls = 0, cancels = 0;
    final pending = Completer<bool>();
    final result = AndroidDialogConfirm.show(
      context,
      title: '删除照片？',
      confirmText: '删除',
      type: .error,
      onConfirm: () {
        calls++;
        return pending.future;
      },
      onCancel: () {
        cancels++;
        return true;
      },
      child: '照片将在回收站中保留 30 天。',
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Button>(button('删除')).variant, ComponentVariant.text);
    expect(tester.widget<Button>(button('删除')).type, ThemeType.error);
    expect(tester.widget<Button>(button('取消')).type, ThemeType.primary);
    expect(tester.getTopLeft(button('删除')).dx - tester.getTopRight(button('取消')).dx, 8);
    for (final label in ['删除', '取消']) {
      final target = button(label);
      final face = find
          .descendant(of: target, matching: find.byWidgetPredicate((w) => w is Div && w.style?.borderRadius != null))
          .first;
      expect(tester.getSize(target), const Size(64, 36));
      expect(tester.getSize(face), const Size(64, 36));
      expect(tester.getCenter(target), tester.getCenter(face));
      expect(tester.getBottomLeft(find.byType(AndroidDialog)).dy - tester.getBottomLeft(face).dy, 8);
      final semantics = tester.getSemantics(
        find.descendant(
          of: target,
          matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true),
        ),
      );
      expect(semantics.rect.size, const Size(64, 36));
      expect(semantics, isSemantics(isButton: true, hasTapAction: true));
    }
    await tester.tapAt(tester.getCenter(button('删除')) - const .new(0, 17));
    await tester.pump();
    expect(tester.widget<Button>(button('删除')).loading, isTrue);
    expect(tester.widget<Button>(button('取消')).disabled, isTrue);
    await tester.tap(button('删除'));
    await tester.tap(button('取消'));
    await tester.tapAt(Offset(5, 5));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect((calls, cancels), (1, 0));
    expect(find.byType(AndroidDialogConfirm), findsOneWidget);
    pending.complete(true);
    await tester.pumpAndSettle();
    expect(await result, isTrue);
  });

  testWidgets('确认框按实际按钮样式布局，边缘可取消并返回 false', (tester) async {
    final context = await mount(tester);
    final result = AndroidDialogConfirm.show(
      context,
      style: const .new(vars: {Tokens.button: ButtonThemeData(minHeight: 60)}),
      child: '是否继续？',
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(button('确定')).height, 60);
    expect(tester.getSize(button('取消')).height, 60);
    await tester.tapAt(tester.getCenter(button('取消')) + const Offset(0, 28));
    await tester.pumpAndSettle();
    expect(await result, isFalse);
  });

  testWidgets('取消的异步否决恢复原位和焦点，再次取消返回 false', (tester) async {
    final context = await mount(tester);
    var count = 0;
    final pending = Completer<bool>();
    final result = AndroidDialogConfirm.show(
      context,
      onCancel: () => ++count == 1 ? pending.future : true,
      child: '保留？',
    );
    await tester.pumpAndSettle();
    final rect = tester.getRect(button('取消'));
    await tester.tap(button('取消'));
    await tester.pump();
    expect(tester.widget<Button>(button('取消')).loading, isTrue);
    expect(tester.widget<Button>(button('确定')).disabled, isTrue);
    expect(tester.getRect(button('取消')), rect);
    pending.complete(false);
    await tester.pumpAndSettle();
    expect(tester.widget<Button>(button('取消')).loading, isFalse);
    await tester.tap(button('取消'));
    await tester.pumpAndSettle();
    expect(await result, isFalse);
  });

  testWidgets('按钮支持 RTL 方向和长文案窄屏换行，可隐藏操作及使用遮罩取消', (tester) async {
    final context = await mount(tester, direction: .rtl);
    final result = AndroidDialogConfirm.show(context, child: 'RTL');
    await tester.pumpAndSettle();
    expect(tester.getCenter(button('确定')).dx, lessThan(tester.getCenter(button('取消')).dx));
    await tester.tapAt(Offset(5, 5));
    await tester.pumpAndSettle();
    expect(await result, isFalse);
    final hidden = AndroidDialogConfirm.show(context, confirmText: null, cancelText: null, child: '只有正文');
    await tester.pumpAndSettle();
    expect(find.byType(Button), findsNothing);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    expect(await hidden, isFalse);
    final long = AndroidDialogConfirm.show(context, confirmText: '确认并立即执行当前操作', cancelText: '保留草稿后取消', child: '长操作');
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(button('确认并立即执行当前操作')).dy, greaterThan(tester.getTopLeft(button('保留草稿后取消')).dy));
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await long;
    expect(tester.takeException(), isNull);
  });

  testWidgets('同步表单否决不丢失输入焦点和草稿，确认完成时结果可用', (tester) async {
    final context = await mount(tester);
    var draft = '';
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final input = AndroidInput(autofocus: true, focusNode: focus, onChanged: (value) => draft = value);
    final result = AndroidDialogConfirm.show(context, onConfirm: () => draft.trim().isNotEmpty, child: input);
    await tester.pumpAndSettle();
    final state = tester.state<InputState>(find.byType(AndroidInput));
    await tester.tap(button('确定'));
    await tester.pumpAndSettle();
    expect(find.byType(AndroidDialogConfirm), findsOneWidget);
    expect(focus.hasFocus, isTrue);
    state.insertText('旅行计划');
    await tester.pump();
    await tester.tap(button('确定'));
    await tester.pumpAndSettle();
    expect(await result, isTrue);
    expect(draft, '旅行计划');
  });

  testWidgets('子弹窗遮盖时旋转，Escape 返回上层真实焦点并显露被滚出正文的控件', (tester) async {
    final context = await mount(tester, direction: .rtl);
    tester.platformDispatcher.textScaleFactorTestValue = 1.65;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final outer = AndroidDialogConfirm.show(
      context,
      title: '调度',
      confirmText: '保存',
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: .min,
          children: [
            const AndroidInput(placeholder: '活动名称'),
            const SizedBox(height: 16),
            Button(
              focusNode: focus,
              onTap: (_) => AndroidDialogConfirm.show(context, title: '选择活动日期', child: '明天'),
              child: '选择日期',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AndroidInput));
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(AndroidDialogConfirm), findsNWidgets(2));
    tester.view.physicalSize = const Size(760, 320);
    tester.view.viewInsets = const FakeViewPadding(bottom: 154);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    final trigger = button('选择日期');
    final body = find.ancestor(of: trigger, matching: find.byType(Scroll)).first;
    expect(focus.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.hasAnyClients, isFalse);
    expect(trigger.hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(trigger).dy, greaterThanOrEqualTo(tester.getTopLeft(body).dy - .01));
    expect(tester.getBottomRight(trigger).dy, lessThanOrEqualTo(tester.getBottomRight(body).dy + .01));
    expect(button('保存').hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(await outer, isFalse);
  });
}
