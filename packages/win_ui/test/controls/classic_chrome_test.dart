import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  testWidgets('经典窗口菜单和状态栏保留原生行高，缩窄时优先留首个分区', (t) async {
    Future<void> build(double width, {double scale = 1}) async {
      await t.pumpWidget(
        WinStage.build(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              WinMenuBar(
                compact: true,
                items: [
                  MenuItem(title: '文件(F)'),
                  MenuItem(title: '编辑(E)'),
                ],
              ),
              WinStatusBar(
                message: Text('就绪'),
                parts: [
                  WinStatusPart(140, Text('第 1 行，第 1 列')),
                  WinStatusPart(50, Text('100%')),
                  WinStatusPart(120, Text('UTF-8')),
                ],
              ),
            ],
          ),
          width: width,
          scale: scale,
        ),
      );
      await t.pumpAndSettle();
    }

    await build(380);
    expect(t.getSize(find.byType(WinStatusBar)).height, 23);
    expect(t.getSize(find.byType(WinMenuBar)).height, 20);
    expect(find.text('UTF-8'), findsOne);
    await build(260);
    expect(find.text('UTF-8'), findsNothing);
    expect(find.text('100%'), findsOne);
    await build(230, scale: 2);
    expect(find.text('100%'), findsNothing);
    expect(find.text('第 1 行，第 1 列'), findsOne);
    expect(t.getSize(find.byType(WinMenuBar)).height, greaterThan(20));
    expect(t.getSize(find.byType(WinStatusBar)).height, greaterThan(23));
  });
}
