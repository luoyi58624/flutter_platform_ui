import 'package:base_ui/base_ui.dart';
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => WidgetsApp(
    color: Color(0xffffffff),
    builder: (_, _) => Overlay.wrap(child: ElView(style: ElStyle(alignment: .center), child: child)),
  );

  Finder label(String value) =>
      find.byWidgetPredicate((w) => w is ElText && w.data == value);

  testWidgets('独立菜单能展开子菜单，选择后只收起子菜单', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      host(
        ElMenu(
          items: [
            ElMenuItem(
              title: '文件',
              children: [ElMenuItem(title: '打开', onPressed: () => calls++)],
            ),
          ],
        ),
      ),
    );
    await tester.tap(label('文件'));
    await tester.pumpAndSettle();
    await tester.tap(label('打开'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(label('文件'), findsOneWidget);
    expect(label('打开'), findsNothing);
    await tester.pumpWidget(host(ElMenu(items: [])));
    expect(find.byType(ElText), findsNothing);
  });

  testWidgets('锚点弹窗中的子项先请求关闭再执行命令，点击子面板属于内部操作', (tester) async {
    final popup = GlobalKey<ElPopupState>();
    final events = <String>[];
    await tester.pumpWidget(
      host(
        ElPopup(
          key: popup,
          placement: .bottomStart,
          dismissOn: {.outsidePress},
          builder: (context) => ElMenu(
            onClose: () {
              events.add('请求关闭');
              ElPopup.of(context).close();
            },
            items: [
              ElMenuItem(
                title: '文件',
                children: [
                  ElMenuItem(title: '打开', onPressed: () => events.add('命令')),
                ],
              ),
            ],
          ),
          child: ElView(style: ElStyle(width: 80, height: 30)),
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pumpAndSettle();
    await tester.tap(label('文件'));
    await tester.pumpAndSettle();
    final pointer = await tester.startGesture(tester.getCenter(label('打开')));
    await tester.pump();
    expect(popup.currentState!.isOpen, isTrue);
    await pointer.up();
    await tester.pumpAndSettle();
    expect(events, ['请求关闭', '命令']);
    expect(find.byType(ElMenu), findsNothing);
  });

  testWidgets('左右键优先处理子菜单，未处理的方向交还外层，Esc 只请求关闭一次', (tester) async {
    final keys = <LogicalKeyboardKey>[];
    var closed = 0;
    await tester.pumpWidget(
      host(
        Focus(
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent) keys.add(event.logicalKey);
            return KeyEventResult.handled;
          },
          child: ElMenu(
            onClose: () => closed++,
            items: [
              ElMenuItem(
                title: '文件',
                children: [ElMenuItem(title: '打开')],
              ),
              ElMenuItem(title: '编辑'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> key(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    await key(LogicalKeyboardKey.arrowDown);
    await key(LogicalKeyboardKey.arrowRight);
    expect(label('打开'), findsOneWidget);
    await key(LogicalKeyboardKey.arrowLeft);
    expect(label('打开'), findsNothing);
    expect(keys, isEmpty);
    await key(LogicalKeyboardKey.arrowLeft);
    await key(LogicalKeyboardKey.arrowDown);
    await key(LogicalKeyboardKey.arrowRight);
    expect(keys, [LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowRight]);
    await key(LogicalKeyboardKey.escape);
    expect(closed, 1);
  });
}
