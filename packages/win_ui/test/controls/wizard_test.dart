import 'dart:async';

import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  Finder button(String name) => find.byWidgetPredicate((w) => w is WinButton && w.child == name);

  Future<List<bool>> start(WidgetTester t, List<WinWizardPage> pages, {double scale = 1}) async {
    final results = <bool>[];
    await t.pumpWidget(
      WinStage.build(
        Builder(
          builder: (context) => WinButton(
            child: '打开',
            onTap: (_) async {
              final result = await WinWizard.show(context, title: '设置向导', pages: pages);
              results.add(result);
            },
          ),
        ),
        scale: scale,
        rtl: scale > 1,
        fluent: scale > 1,
        animations: false,
      ),
    );
    await t.tap(button('打开'));
    await t.pumpAndSettle();
    return results;
  }

  Future<void> alt(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyDownEvent(.altLeft);
    await t.sendKeyEvent(key);
    await t.sendKeyUpEvent(.altLeft);
    await t.pumpAndSettle();
  }

  testWidgets('未访问页不构建，校验失败原地提示；后退保留状态，再次前进刷新摘要，最后一步才确认', (t) async {
    var ready = false;
    var revision = 0;
    var builds = 0;
    final results = await start(t, [
      .new(
        '内容',
        builder: (_) => WinInput(value: '草稿'),
        validate: () => ready ? null : '名称不可为空',
      ),
      .new(
        '摘要',
        builder: (_) {
          builds++;
          return Text('版本：$revision', key: const ValueKey('summary'));
        },
      ),
    ]);
    expect(builds, 0);
    final state = t.state(find.byType(WinInput));
    await alt(t, .keyN);
    expect(t.widget<WinInfoBar>(find.byType(WinInfoBar)).message, '名称不可为空');
    expect(builds, 0);
    ready = true;
    await t.tap(button('下一步(N)'));
    await t.pumpAndSettle();
    expect(find.byType(WinInfoBar), findsNothing);
    expect(find.byType(WinInput), findsNothing);
    expect(builds, greaterThan(0));
    await alt(t, .keyB);
    expect(t.state(find.byType(WinInput)), same(state));
    revision++;
    await alt(t, .keyN);
    expect(t.widget<Text>(find.byKey(const ValueKey('summary'))).data, '版本：1');
    expect(results, isEmpty);
    await alt(t, .keyF);
    expect(results, [true]);
    expect(button('打开').hitTestable(), findsOne);
  });

  testWidgets('等待时不可重复提交；Esc 可取消，迟到结果不能跳走或关闭之后打开的向导', (t) async {
    final gate = Completer<String?>();
    var calls = 0;
    final results = await start(t, [
      .new(
        '验证',
        builder: (_) => const Text('检查输入'),
        validate: () {
          calls++;
          return gate.future;
        },
      ),
    ]);
    await alt(t, .keyF);
    expect(t.widget<WinButton>(button('正在验证…')).disabled, isTrue);
    await alt(t, .keyF);
    expect(calls, 1);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    expect(results, [false]);
    await t.tap(button('打开'));
    await t.pumpAndSettle();
    gate.complete(null);
    await t.pumpAndSettle();
    expect(button('完成(F)').hitTestable(), findsOne);
    expect(results, [false]);
    await t.tap(button('完成(F)'));
    await t.pumpAndSettle();
    expect(results, [false, true]);
  });

  testWidgets('窄屏大字向导能滚动到末尾，切换布局时保留输入框与焦点，取消不产生确认结果', (t) async {
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const .new(920, 760);
    final node = FocusNode();
    addTearDown(node.dispose);
    final results = await start(t, [
      .new(
        '创建',
        description: '输入名称和说明。',
        builder: (_) => Column(
          mainAxisSize: .min,
          children: [
            WinInput(focusNode: node),
            Text('多行说明。' * 80),
          ],
        ),
      ),
      .new('完成', builder: (_) => const SizedBox.shrink()),
    ], scale: 1.4);
    final field = t.state(find.byType(WinInput));
    node.requestFocus();
    await t.pumpAndSettle();
    t.view.physicalSize = const .new(306, 320);
    await t.pumpAndSettle();
    expect(t.state(find.byType(WinInput)), same(field));
    expect(node.hasFocus, isTrue);
    final cancel = button('取消');
    await ScrollScope.reveal(t.element(cancel));
    await t.pumpAndSettle();
    expect(cancel.hitTestable(), findsOne);
    await t.tap(cancel);
    await t.pumpAndSettle();
    expect(results, [false]);
  });
}
