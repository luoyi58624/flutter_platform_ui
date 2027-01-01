import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  const title = '项目成员权限变更确认：请核对当前发布项目所有参与人的姓名与账号';
  const target = ValueKey('editor');
  final editor = find.byKey(target);
  const cancel = '放弃本次修改', confirm = '保存修改并通知成员';
  Finder button(String label) => find.byWidgetPredicate((w) => w is Button && w.child == label);

  void resize(WidgetTester tester, Size size, double keyboard) {
    tester.view.physicalSize = size;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  }

  /// 操作必须整块处于键盘上方；只检查中心点发现不了半行文字与失效热区。
  void visible(WidgetTester tester, Finder target) {
    final rect = tester.getRect(target);
    final view = tester.view;
    expect(rect.top, greaterThanOrEqualTo(9.99));
    expect(rect.bottom, lessThanOrEqualTo(view.physicalSize.height - view.viewInsets.bottom - 9.99));
    for (final y in [-.9, 0.0, .9]) {
      expect(target.hitTestable(at: Alignment(0, y)), findsOneWidget);
    }
  }

  Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  Future<InputState> open(
    WidgetTester tester,
    List<bool> attempts, {
    bool custom = false,
    TextDirection direction = TextDirection.rtl,
    String yes = confirm,
    String back = cancel,
  }) async {
    final origin = GlobalKey();
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);
    resize(tester, const Size(280, 760), 0);
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox.expand(key: origin),
        direction: direction,
        brightness: direction == .rtl ? .dark : .light,
      ),
    );
    const body = Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        Div(child: '项目编号 2026-02'),
        SizedBox(height: 16),
        Div(child: '联络人手机号与姓名'),
        SizedBox(height: 12),
        Input(key: target, autofocus: true, themeData: AndroidInputThemeData(error: true)),
        SizedBox(height: 8),
        Div(style: Style(fontSize: 12), child: '请填写完整姓名和手机号'),
      ],
    );
    AndroidDialogConfirm.show(
      origin.currentContext!,
      title: title,
      confirmText: yes,
      cancelText: back,
      onConfirm: () {
        attempts.add(true);
        return false;
      },
      onCancel: () {
        attempts.add(false);
        return false;
      },
      child: custom ? const Scroll(primary: false, children: [body]) : body,
    );
    await tester.pumpAndSettle();
    final state = tester.state<InputState>(editor);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '周ming',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange(start: 1, end: 5),
      ),
    );
    resize(tester, const Size(280, 760), 320);
    await tester.pumpAndSettle();
    resize(tester, const Size(760, 320), 154);
    await tester.pumpAndSettle();
    expect(tester.state<InputState>(editor), same(state));
    expect(state.isComposing, isTrue);
    expect(state.text, '周ming');
    expect(tester.testTextInput.hasAnyClients, isTrue);
    visible(tester, editor);
    return state;
  }

  for (final direction in TextDirection.values) {
    testWidgets('$direction 双倍字号长标题、横屏键盘与 90 高极限：每次 Tab 与旋转后保留原焦点和完整热区', (tester) async {
      final attempts = <bool>[];
      final state = await open(tester, attempts, direction: direction);
      visible(tester, button(cancel));
      visible(tester, button(confirm));
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.tab);
      resize(tester, const Size(460, 300), 190);
      await tester.pumpAndSettle();
      visible(tester, button(confirm));
      await key(tester, LogicalKeyboardKey.enter);
      expect(attempts, [true]);
      for (final next in [editor, button(cancel), button(confirm)]) {
        await key(tester, LogicalKeyboardKey.tab);
        visible(tester, next);
      }
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await key(tester, LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      visible(tester, button(cancel));
      await key(tester, LogicalKeyboardKey.enter);
      expect(attempts, [true, false]);
      resize(tester, const Size(280, 760), 0);
      await tester.pumpAndSettle();
      expect(tester.state<InputState>(editor), same(state));
      expect(state.text, '周ming');
      await key(tester, LogicalKeyboardKey.escape);
    }, variant: TargetPlatformVariant.only(.android));
  }

  testWidgets('两项操作各自折为两行，切换焦点时整项可见，不因上一行滚出视口跳过确认', (tester) async {
    const yes = '保存团队设置并立即发送通知';
    const back = '保留原有项目并放弃修改';
    final attempts = <bool>[];
    await open(tester, attempts, yes: yes, back: back);
    await key(tester, LogicalKeyboardKey.tab);
    await key(tester, LogicalKeyboardKey.tab);
    resize(tester, const Size(460, 300), 150);
    await tester.pumpAndSettle();
    visible(tester, button(yes));
    expect(tester.getSize(button(yes)).height, greaterThan(48));
    for (final focus in [editor, button(back), button(yes)]) {
      await key(tester, LogicalKeyboardKey.tab);
      visible(tester, focus);
    }
    await key(tester, LogicalKeyboardKey.enter);
    expect(attempts, [true]);
    await key(tester, LogicalKeyboardKey.escape);
  }, variant: TargetPlatformVariant.only(.android));

  testWidgets('手动拖动操作区仍可取消；弹层否决不触发另一个按钮，也不结束输入法组字', (tester) async {
    final attempts = <bool>[];
    final state = await open(tester, attempts);
    resize(tester, const Size(460, 300), 150);
    await tester.pumpAndSettle();
    visible(tester, button(confirm));
    await tester.dragFrom(tester.getCenter(button(confirm)), const Offset(0, 88), touchSlopY: 4);
    await tester.pumpAndSettle();
    visible(tester, button(cancel));
    expect(attempts, isEmpty);
    await tester.tap(button(cancel));
    await tester.pumpAndSettle();
    expect(attempts, [false]);
    expect(state.focused && state.isComposing, isTrue);
    await key(tester, LogicalKeyboardKey.escape);
  }, variant: TargetPlatformVariant.only(.android));

  testWidgets('自带独立 Scroll 的正文不因自定义标题区域挤掉双倍字输入框', (tester) async {
    final state = await open(tester, [], custom: true, yes: '保存', back: '取消');
    visible(tester, button('保存'));
    visible(tester, button('取消'));
    resize(tester, const Size(280, 760), 0);
    await tester.pumpAndSettle();
    expect(tester.state<InputState>(editor), same(state));
    expect(state.isComposing, isTrue);
    await key(tester, LogicalKeyboardKey.escape);
  }, variant: TargetPlatformVariant.only(.android));
}
