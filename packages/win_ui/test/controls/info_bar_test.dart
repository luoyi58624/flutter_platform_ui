import 'package:core_widgets/cores.dart' show Text;
import 'package:flutter/widgets.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/text.dart';
import '../support/stage.dart';

void main() {
  testWidgets('信息条保留编辑焦点；操作、关闭独立触发，是否隐藏由外部决定', (t) async {
    final field = FocusNode();
    addTearDown(field.dispose);
    var action = 0, closed = 0;
    Widget host(bool show) => WinStage.build(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          WinInput(focusNode: field, autofocus: true),
          if (show)
            WinInfoBar(
              '此设备暂时离线。',
              title: '同步已暂停',
              severity: .warning,
              action: WinButton(onTap: (_) => action++, child: '重试'),
              onClose: () => closed++,
            ),
        ],
      ),
      width: 610,
      fluent: true,
    );
    await t.pumpWidget(host(false));
    await t.pumpAndSettle();
    expect(field.hasPrimaryFocus, true);
    await t.pumpWidget(host(true));
    await t.pumpAndSettle();
    expect(field.hasPrimaryFocus, true);
    final bar = find.byType(WinInfoBar);
    final label = find.winText('此设备暂时离线。', contains: true);
    final command = find.byType(WinButton);
    expect(t.getTopRight(label).dx, lessThan(t.getTopLeft(command).dx));
    await t.tap(command);
    await t.pumpAndSettle();
    expect(action, 1);
    expect(closed, 0);
    await t.tap(find.byWidgetPredicate((w) => w is WinCommandButton && w.tooltip == '关闭消息'));
    await t.pumpAndSettle();
    expect(closed, 1);
    expect(bar, findsOne);
    await t.pumpWidget(host(false));
    await t.pumpAndSettle();
    expect(bar, findsNothing);
  });
  testWidgets('四种状态有对应形状与读屏标签，窄屏大字和反向布局将操作放在下方', (t) async {
    for (final status in WinSeverity.values) {
      await t.pumpWidget(
        WinStage.build(
          WinInfoBar('请连接到 WLAN 再试一次。', severity: status, action: const Text('前往设置')),
          dark: true,
          width: 178,
          rtl: true,
          scale: 1.8,
        ),
      );
      await t.pumpAndSettle();
      expect(find.semantics.byLabel(status.label), findsOne);
      expect(t.widget<WinIcon>(find.byType(WinIcon)).symbol, status.symbol);
      expect(
        t.getTopLeft(find.winText('前往设置')).dy,
        greaterThan(t.getBottomLeft(find.winText('请连接到', contains: true)).dy),
      );
      expect(find.byType(WinCommandButton), findsNothing);
      expect(t.takeException(), isNull);
    }
  });
}
