import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

void main() {
  for (final overflow in [false, true]) {
    testWidgets('鼠标实际移动才触发拖放，不误吞按钮点击，滚动容器溢出=$overflow', (t) async {
      final events = <String>[];
      var enters = 0;
      const button = ValueKey('source');
      const target = ValueKey('target');
      await t.pumpWidget(
        WidgetsApp(
          color: const Color(0xff345678),
          pageRouteBuilder: <T>(settings, builder) =>
              PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
          home: ComponentProvider(
            components: const WinComponents(),
            child: Center(
              child: SizedBox(
                width: 520,
                height: 56,
                child: SingleChildScrollView(
                  scrollDirection: .horizontal,
                  child: Row(
                    children: [
                      WinDraggable<String>(
                        data: '文件',
                        onDragStarted: () => events.add('开始'),
                        onDragCompleted: () => events.add('完成'),
                        onDraggableCanceled: (_, _) => events.add('取消'),
                        feedback: const Text('拖放预览'),
                        child: WinCommandButton(
                          key: button,
                          onPressed: () => events.add('点击'),
                          width: 112,
                          height: 54,
                          child: '命令按钮',
                        ),
                      ),
                      DragTarget<String>(
                        key: target,
                        onAcceptWithDetails: (data) => events.add(data.data),
                        builder: (context, _, _) => MouseRegion(
                          cursor: SystemMouseCursors.text,
                          onEnter: (_) => enters++,
                          child: const SizedBox(width: 152, height: 54),
                        ),
                      ),
                      if (overflow) const SizedBox(width: 900),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final from = t.getCenter(find.byKey(button));
      await t.tapAt(from, kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      expect(events, ['点击']);
      events.clear();
      final mouse = await t.startGesture(from, kind: PointerDeviceKind.mouse);
      await t.pump();
      expect(find.text('拖放预览'), findsNothing);
      await mouse.moveBy(const Offset(2, 1));
      await t.pump();
      expect(events, isEmpty);
      await mouse.moveBy(const Offset(3, 1));
      await t.pump();
      expect(events, ['开始']);
      expect(find.text('拖放预览'), findsOne);
      await mouse.moveTo(t.getCenter(find.byKey(target)));
      await t.pump();
      expect(enters, 0, reason: '查找放置目标不能触发普通悬停');
      await mouse.up();
      await t.pumpAndSettle();
      expect(events, ['开始', '文件', '完成']);
      expect(enters, 1, reason: '松手时重新命中指针下的内容');
      expect(find.text('拖放预览'), findsNothing);
      events.clear();
      final right = await t.startGesture(from, kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
      await right.moveBy(const Offset(120, 0));
      await right.up();
      await t.pumpAndSettle();
      expect(events, isEmpty);
    });
  }
}
