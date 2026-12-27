import 'package:core_widgets/base_widgets.dart' show PopupBubble;
import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  final anchor = find.byKey(const ValueKey('anchor'));
  final inside = find.byKey(const ValueKey('inside'));
  final away = find.byKey(const ValueKey('away'));

  testWidgets('触发器点击只开关一次，面板内外与 Escape 的焦点归属分明', (t) async {
    final before = FocusNode(), after = FocusNode(), edit = FocusNode();
    addTearDown(before.dispose);
    addTearDown(after.dispose);
    addTearDown(edit.dispose);
    final steps = <bool>[];
    var count = 0;
    await t.pumpWidget(
      WinStage.build(
        Row(
          mainAxisAlignment: .spaceBetween,
          children: [
            WinFlyout(
              onOpenChanged: steps.add,
              trigger: (context, flyout) => WinButton(
                key: const ValueKey('anchor'),
                focusNode: before,
                child: '打开',
                onTap: (_) => flyout.toggle(),
              ),
              builder: (context, flyout) => WinInput(
                key: const ValueKey('inside'),
                focusNode: edit,
                autofocus: true,
                onSubmitted: (_) => flyout.close(),
              ),
            ),
            WinButton(key: const ValueKey('away'), focusNode: after, child: '其他', onTap: (_) => count++),
          ],
        ),
        width: 540,
      ),
    );
    expect(inside, findsNothing);
    await t.tap(anchor);
    await t.pumpAndSettle();
    expect(edit.hasFocus, isTrue);
    await t.tap(inside);
    await t.pumpAndSettle();
    expect(steps, [true]);
    await t.tap(anchor);
    await t.pumpAndSettle();
    expect(inside, findsNothing);
    expect(steps, [true, false]);
    before.requestFocus();
    await t.pumpAndSettle();
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(edit.hasFocus, isTrue);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    expect(before.hasFocus, isTrue);
    await t.tap(anchor);
    await t.pumpAndSettle();
    await t.tap(away);
    await t.pumpAndSettle();
    expect(count, 1);
    expect(after.hasFocus, isTrue);
    expect(steps, [true, false, true, false, true, false]);
  });

  testWidgets('提示自动避让顶边，移除时不保留弹出内容或命中；主操作先关闭再执行', (t) async {
    final handle = GlobalKey<WinFlyoutState>();
    var done = false;
    await t.pumpWidget(
      WinStage.build(
        Column(
          children: [
            WinTeachingTip(
              flyoutKey: handle,
              title: '批注',
              message: '在此添加批注。',
              actionLabel: '添加',
              trigger: (_, flyout) =>
                  WinButton(key: const ValueKey('anchor'), child: '提示', onTap: (_) => flyout.open()),
              action: () {
                expect(handle.currentState!.isOpen, isFalse);
                done = true;
              },
            ),
          ],
        ),
        fluent: true,
        rtl: true,
        dark: true,
      ),
    );
    final bubble = find.byType(PopupBubble);
    handle.currentState!.open();
    handle.currentState!.open();
    await t.pumpAndSettle();
    expect(t.getTopLeft(bubble).dy, greaterThan(t.getBottomLeft(anchor).dy));
    await t.tap(find.byWidgetPredicate((w) => w is WinButton && w.child == '添加'));
    await t.pumpAndSettle();
    expect(done, isTrue);
    expect(bubble, findsNothing);
    handle.currentState!.open();
    await t.pump();
    await t.pumpWidget(WinStage.build(const Text('完成')));
    await t.pumpAndSettle();
    expect(bubble, findsNothing);
    expect(handle.currentState, isNull);
  });

  testWidgets('小屏内超长内容可滚动至末端，关闭轻触取消后允许外部操作', (t) async {
    t.view.physicalSize = const .new(336, 330);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final handle = GlobalKey<WinFlyoutState>();
    await t.pumpWidget(
      WinStage.build(
        WinFlyout(
          key: handle,
          lightDismiss: false,
          width: 450,
          trigger: (_, flyout) => WinButton(child: '打开', onTap: (_) => flyout.open()),
          builder: (_, flyout) => Column(
            mainAxisSize: .min,
            children: [
              Text('这是一段较长的正文。' * 45),
              WinButton(key: const ValueKey('inside'), child: '应用', onTap: (_) => flyout.close()),
            ],
          ),
        ),
        animations: false,
        scale: 2,
      ),
    );
    handle.currentState!.open();
    await t.pumpAndSettle();
    await t.tapAt(const .new(3, 3));
    await t.pumpAndSettle();
    expect(inside, findsOne);
    await ScrollScope.reveal(t.element(inside));
    await t.pumpAndSettle();
    expect(inside.hitTestable(), findsOne);
    await t.tap(inside);
    await t.pumpAndSettle();
    expect(inside, findsNothing);
  });
}
