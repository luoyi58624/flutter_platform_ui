import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  Future<void> open(WidgetTester t, void Function(BuildContext) show, {double scale = 1, bool rtl = false}) async {
    await t.pumpWidget(
      WinStage.build(
        Builder(
          builder: (context) => WinButton(onTap: (_) => show(context), child: '打开'),
        ),
        scale: scale,
        dark: rtl,
        rtl: rtl,
      ),
    );
    await t.tap(find.byType(WinButton));
    await t.pumpAndSettle();
  }

  testWidgets('任务对话框：惰性展开、复选状态和命令结果绑定，连续激活不会退出外层路由', (t) async {
    final responses = <WinTaskResult<String>?>[];
    var builds = 0;
    await open(t, (context) async {
      responses.add(
        await WinTaskDialog<String>(
          title: '文件冲突',
          instruction: '替换或跳过文件',
          message: '目标有同名文件。',
          details: Builder(
            builder: (_) {
              builds++;
              return const Text('版本 2');
            },
          ),
          verification: '对剩余项目执行同样的操作',
          links: const [
            .new('replace', '替换', disabled: true),
            .new('keep', '保留两个文件', note: '为副本生成新的文件名。'),
          ],
          buttons: const [.new('skip', '跳过')],
          defaultValue: 'replace',
        ).show(context),
      );
    });
    expect(builds, 0);
    final right = t.getRect(find.byType(WinDialog)).right;
    final skip = find.byWidgetPredicate((w) => w is WinButton && w.child == '跳过');
    expect(right - t.getRect(skip).right, closeTo(11, 1), reason: '有复选项时底栏命令仍然靠右');
    await t.tap(find.byType(WinCommandLink).first);
    await t.pumpAndSettle();
    expect(responses, isEmpty);
    await t.tap(find.byType(WinCheckbox));
    await t.pumpAndSettle();
    final expand = find.byWidgetPredicate((w) => w is WinCommandButton && w.semanticLabel == '显示详细信息');
    await t.tap(expand);
    await t.pumpAndSettle();
    expect(builds, 1);
    expect(t.widget<WinCheckbox>(find.byType(WinCheckbox)).value, isTrue);
    final link = t.widget<WinCommandLink>(find.byType(WinCommandLink).last);
    link.onPressed!();
    link.onPressed!();
    await t.pumpAndSettle();
    expect(responses, [(value: 'keep', checked: true)]);
    expect(find.byType(WinDialog), findsNothing);
    expect(find.byType(WinButton), findsOne);
  });

  testWidgets('消息框 Enter 响应初始按钮，无法取消的两项选择禁止 Esc，Alt+N 只返回“否”', (t) async {
    final results = <WinMessageResult>[];
    await open(t, (context) async {
      results.add(
        await WinMessageBox.show(
          context,
          title: '完成',
          message: '是否继续？',
          icon: .question,
          buttons: .yesNo,
          defaultButton: .no,
        ),
      );
    });
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    expect(find.byType(WinDialog), findsOne);
    expect(t.widget<WinCommandButton>(find.byType(WinCommandButton)).onPressed, isNull);
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(results, [WinMessageResult.no]);
    await t.tap(find.byType(WinButton));
    await t.pumpAndSettle();
    await t.sendKeyDownEvent(.altLeft);
    await t.sendKeyEvent(.keyN);
    await t.sendKeyUpEvent(.altLeft);
    await t.pumpAndSettle();
    expect(results, [WinMessageResult.no, WinMessageResult.no]);
  });

  testWidgets('标准组合遵循 Win32 关闭规则，取消与否不同', (t) async {
    for (final buttons in WinMessageButtons.values) {
      WinMessageResult? result;
      await open(t, (context) async {
        result = await WinMessageBox.show(
          context,
          title: buttons.name,
          message: '消息',
          buttons: buttons,
          icon: .warning,
        );
      });
      await t.sendKeyEvent(.escape);
      await t.pumpAndSettle();
      if (buttons == .ok || buttons.valuesInOrder.contains(WinMessageResult.cancel)) {
        expect(result, buttons == .ok ? WinMessageResult.ok : WinMessageResult.cancel);
      } else {
        expect(result, isNull);
        await t.sendKeyEvent(.enter);
        await t.pumpAndSettle();
        expect(result, buttons.valuesInOrder.first);
      }
    }
  });

  testWidgets('小屏、长正文、大字和 RTL 下按钮可达；没有任何可用操作仍可关闭', (t) async {
    t.view.physicalSize = const .new(328, 286);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await open(
      t,
      (context) {
        WinTaskDialog<int>(
          title: '操作',
          instruction: '检查出现的问题',
          message: '很长的详细描述' * 14,
          allowClose: false,
          details: const Text('已展开'),
          verification: '在下次登录时再次显示此消息',
          buttons: const [.new(0, '重试', disabled: true), .new(1, '下一步', disabled: true)],
        ).show(context);
      },
      scale: 2,
      rtl: true,
    );
    final button = find.byWidgetPredicate((w) => w is WinButton && w.child == '下一步');
    await ScrollScope.reveal(t.element(button));
    await t.pumpAndSettle();
    expect(button.hitTestable(), findsOne);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    expect(find.byType(WinDialog), findsNothing);
  });
}
