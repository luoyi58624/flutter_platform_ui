import 'package:core_widgets/cores.dart' show RenderDiv, Text;
import 'package:flutter/widgets.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/text.dart';
import '../support/stage.dart';

void main() {
  testWidgets('属性行不沿用桌面宿主的白字，亮暗模式下标签和标量值使用同一套前景色', (t) async {
    for (final dark in [false, true]) {
      await t.pumpWidget(
        WinStage.build(
          DefaultTextStyle(
            style: .new(color: .new(dark ? 0xff000000 : 0xffffffff)),
            child: const WinPropertyRow('计划名称', '工作文档'),
          ),
          dark: dark,
        ),
      );
      final paragraphs = find.descendant(of: find.byType(WinPropertyRow), matching: find.byType(Text));
      expect(paragraphs, findsNWidgets(2));
      for (final paragraph in paragraphs.evaluate()) {
        final render = paragraph.findRenderObject()! as RenderDiv;
        expect(render.committedResolvedStyle.textStyle.color, Color(dark ? 0xfff5f5f5 : 0xff000000));
      }
    }
  });

  testWidgets('分组框标题顺应方向，属性行共享标签列，编辑器能独立交互', (t) async {
    var taps = 0;
    addTearDown(t.view.reset);
    for (final (rtl, fluent) in [(false, false), (true, false), (false, true), (true, true)]) {
      final dpi = rtl ? 1.75 : 1.0;
      t.view.devicePixelRatio = dpi;
      t.view.physicalSize = const Size(800, 600) * dpi;
      await t.pumpWidget(
        WinStage.build(
          WinGroupBox(
            title: '服务',
            child: Column(
              mainAxisSize: .min,
              children: [
                const WinPropertyRow('服务名称', 'Spooler'),
                const WinPropertyRow('PID', 2272),
                WinPropertyRow('服务状态', WinButton(child: '停止', onTap: (_) => taps++)),
              ],
            ),
          ),
          rtl: rtl,
          fluent: fluent,
          dark: rtl,
          width: 420,
        ),
      );
      await t.pumpAndSettle();
      final box = t.getRect(find.byType(WinGroupBox));
      final title = t.getRect(find.winText('服务'));
      // Win10 组框标题距起始边固定 8 个物理像素，设置页仍按逻辑像素布局。
      expect(rtl ? box.right - title.right : title.left - box.left, closeTo(fluent ? 12 : 8 / dpi, .01));
      expect(find.semantics.byLabel('服务'), findsOne);
      expect(t.getTopLeft(find.winText('Spooler')).dx, t.getTopLeft(find.winText('2272')).dx);
      expect(t.getTopLeft(find.winText('Spooler')).dy, t.getTopLeft(find.winText('服务名称')).dy);
      await t.tap(find.byType(WinButton));
      await t.pumpAndSettle();
    }
    expect(taps, 4);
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
    expect(t.getRect(find.winText('7200 MB')).top, greaterThan(t.getRect(find.winText('正在使用')).bottom));
    expect(t.takeException(), isNull);
  });
}
