import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  testWidgets('分组框标题顺应方向，属性行共享标签列，编辑器能独立交互', (t) async {
    var taps = 0;
    for (final rtl in [false, true]) {
      await t.pumpWidget(
        WinStage.build(
          WinGroupBox(
            title: '服务',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const WinPropertyRow('服务名称', 'Spooler'),
                const WinPropertyRow('PID', 2272),
                WinPropertyRow('服务状态', WinButton(child: '停止', onTap: (_) => taps++)),
              ],
            ),
          ),
          rtl: rtl,
          dark: rtl,
          width: 420,
        ),
      );
      await t.pumpAndSettle();
      final box = t.getRect(find.byType(WinGroupBox));
      final title = t.getRect(find.text('服务'));
      expect(rtl ? box.right - title.right : title.left - box.left, closeTo(12, 1));
      expect(find.bySemanticsLabel('服务'), findsOne);
      expect(t.getTopLeft(find.text('Spooler')).dx, t.getTopLeft(find.text('2272')).dx);
      expect(t.getTopLeft(find.text('Spooler')).dy, t.getTopLeft(find.text('服务名称')).dy);
      await t.tap(find.byType(WinButton));
      await t.pumpAndSettle();
    }
    expect(taps, 2);
  });

  testWidgets('窄栏大文字时改为上下布局，色块与标签不挤压长属性值', (t) async {
    await t.pumpWidget(
      WinStage.build(
        const SingleChildScrollView(
          child: WinGroupBox(
            title: '内存使用情况',
            child: WinPropertyRow('正在使用', '7200 MB', leading: ColoredBox(color: Color(0xff84bd45))),
          ),
        ),
        width: 176,
        scale: 1.75,
      ),
    );
    await t.pumpAndSettle();
    expect(t.getRect(find.text('7200 MB')).top, greaterThan(t.getRect(find.text('正在使用')).bottom));
    expect(t.takeException(), isNull);
  });
}
