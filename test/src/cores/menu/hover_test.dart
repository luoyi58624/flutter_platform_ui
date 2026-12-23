import 'package:base_ui/base_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

class _DesktopComponents extends Components {
  @override
  bool get isDesktop => true;
}

const _items = [
  MenuItem(
    title: '查看',
    children: [
      MenuItem(
        title: '图标',
        children: [MenuItem(title: '大图标')],
      ),
      MenuItem(title: '列表'),
    ],
  ),
  MenuItem(
    title: '排序',
    children: [MenuItem(title: '日期')],
  ),
  MenuItem(title: '刷新'),
  MenuItem.divider(),
  MenuItem(
    title: '禁用',
    disabled: true,
    children: [MenuItem(title: '隐藏')],
  ),
];

Finder _label(String text) => find.byWidgetPredicate((w) => w is Text && w.data == text);

void _expectFocus(String title) {
  final focus = FocusManager.instance.primaryFocus?.context;
  expect(find.ancestor(of: _label(title), matching: find.byElementPredicate((e) => e == focus)), findsOneWidget);
}

Widget _host({
  HoverIntent intent = Menu.defaultHoverIntent,
  List<MenuItem> items = _items,
  double gap = 0,
  bool left = false,
}) => WidgetsApp(
  color: Color(0xffffffff),
  builder: (_, _) => ComponentProvider(
    components: _DesktopComponents(),
    child: Overlay.wrap(
      child: Div(
        style: Style(alignment: left ? Alignment.centerRight : Alignment.centerLeft),
        child: Menu(
          items: items,
          hoverIntent: intent,
          style: MenuStyle(
            style: Style(width: 140),
            itemStyle: Style(minHeight: 30, alignment: Alignment.centerLeft),
            dividerStyle: Style(height: 8),
            submenuOffset: Offset(gap, 0),
          ),
        ),
      ),
    ),
  ),
);

extension on WidgetTester {
  Future<TestGesture> mouse({HoverIntent intent = Menu.defaultHoverIntent, double gap = 0, bool left = false}) async {
    await pumpWidget(_host(intent: intent, gap: gap, left: left));
    await pumpAndSettle();
    final mouse = await createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    return mouse;
  }

  Future<void> move(TestGesture pointer, String title, [int ms = 0]) async {
    await pointer.moveTo(getCenter(_label(title)));
    await pump();
    if (ms > 0) await waitMs(ms);
  }

  Future<void> waitMs(int ms) => pump(Duration(milliseconds: ms));
}

void main() {
  testWidgets('默认进入即聚焦，到 150ms 才展开，子菜单独立计时', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 149);
    _expectFocus('查看');
    expect(_label('图标'), findsNothing);
    await tester.waitMs(1);
    expect(_label('图标'), findsOneWidget);
    await tester.move(mouse, '图标', 149);
    expect(_label('大图标'), findsNothing);
    await tester.waitMs(1);
    expect(_label('大图标'), findsOneWidget);
    await tester.move(mouse, '列表');
    expect(_label('大图标'), findsNothing);
    expect(_label('图标'), findsOneWidget);
  });

  testWidgets('快速掠过、原路折返均从最后进入开始计时，移出后不会补弹', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 100);
    await tester.move(mouse, '排序', 100);
    expect(_label('图标'), findsNothing);
    await tester.move(mouse, '查看', 149);
    expect(_label('日期'), findsNothing);
    expect(_label('图标'), findsNothing);
    await tester.waitMs(1);
    expect(_label('图标'), findsOneWidget);
    for (final target in ['刷新', '禁用']) {
      await tester.move(mouse, '排序', 100);
      expect(_label('图标'), findsNothing);
      await tester.move(mouse, target, 300);
      expect(_label('日期'), findsNothing);
      expect(_label('隐藏'), findsNothing);
    }
    await tester.move(mouse, '查看', 149);
    await mouse.moveTo(Offset(500, 10));
    await tester.waitMs(200);
    expect(_label('图标'), findsNothing);
  });

  testWidgets('长时间快速来回划过，两行都只响应最后一次完整停留', (tester) async {
    final mouse = await tester.mouse();
    for (var i = 0; i < 30; i++) {
      await tester.move(mouse, i.isEven ? '查看' : '排序', 40);
      expect(find.byType(Menu), findsOneWidget);
    }
    await tester.waitMs(109);
    expect(find.byType(Menu), findsOneWidget);
    await tester.waitMs(1);
    expect(_label('日期'), findsOneWidget);
    expect(_label('图标'), findsNothing);
  });

  testWidgets('离开候选行到分割线也会取消等待，不依赖下一行取得焦点', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 149);
    final divider = (tester.getCenter(_label('刷新')) + tester.getCenter(_label('禁用'))) / 2;
    await mouse.moveTo(divider);
    await tester.waitMs(200);
    expect(_label('图标'), findsNothing);
  });

  testWidgets('移动容差累计计算，超过起点距离才重新计时', (tester) async {
    final mouse = await tester.mouse(intent: HoverIntent(openDelay: Duration(milliseconds: 80), moveTolerance: 5));
    final origin = tester.getCenter(_label('查看'));
    await tester.move(mouse, '查看', 60);
    await mouse.moveTo(origin + Offset(4, 0));
    await tester.waitMs(10);
    await mouse.moveTo(origin + Offset(6, 0));
    await tester.waitMs(79);
    expect(_label('图标'), findsNothing);
    await mouse.moveTo(origin + Offset(11, 0));
    await tester.waitMs(1);
    expect(_label('图标'), findsOneWidget);
  });

  testWidgets('禁用鼠标悬停时仍然可以点击展开', (tester) async {
    final mouse = await tester.mouse(intent: HoverIntent(devices: {}));
    await tester.move(mouse, '查看', 500);
    expect(_label('图标'), findsNothing);
    await mouse.down(tester.getCenter(_label('查看')));
    await mouse.up();
    await tester.pump();
    expect(_label('图标'), findsOneWidget);
  });

  testWidgets('倒计时内点击立刻展开，切换父项后旧计时不能重开', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 80);
    await mouse.down(tester.getCenter(_label('查看')));
    await mouse.up();
    await tester.pump();
    expect(_label('图标'), findsOneWidget);
    await tester.move(mouse, '排序', 100);
    expect(_label('图标'), findsNothing);
    expect(_label('日期'), findsNothing);
    await tester.waitMs(50);
    expect(_label('日期'), findsOneWidget);
  });

  testWidgets('切回父面板时取消子面板内的待展开任务', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 150);
    await tester.move(mouse, '图标', 149);
    await tester.move(mouse, '排序');
    expect(_label('图标'), findsNothing);
    await tester.waitMs(150);
    expect(_label('大图标'), findsNothing);
    expect(_label('日期'), findsOneWidget);
  });

  testWidgets('按住父项超过延迟也不抢先展开，松开后不重复挂载', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 100);
    await mouse.down(tester.getCenter(_label('查看')));
    await tester.waitMs(200);
    expect(_label('图标'), findsNothing);
    await mouse.up();
    await tester.pump();
    final child = tester.element(_label('图标'));
    await tester.waitMs(300);
    expect(tester.element(_label('图标')), same(child));
  });

  for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.arrowRight]) {
    testWidgets('等待时按 ${key.keyLabel} 立即进入，键盘返回后不会重新弹出', (tester) async {
      final mouse = await tester.mouse();
      await tester.move(mouse, '查看', 50);
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      _expectFocus('图标');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(_label('图标'), findsNothing);
      await tester.waitMs(300);
      expect(_label('图标'), findsNothing);
    });
  }

  testWidgets('等待时用上下键切换，旧计时和新行都不自动展开', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 149);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.waitMs(300);
    _expectFocus('排序');
    expect(_label('图标'), findsNothing);
    expect(_label('日期'), findsNothing);
  });

  testWidgets('修改配置、移除候选行和销毁面板会撤销等待', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 130);
    await tester.pumpWidget(_host(intent: HoverIntent(openDelay: Duration.zero)));
    await tester.waitMs(200);
    expect(_label('图标'), findsNothing);
    await tester.move(mouse, '排序');
    expect(_label('日期'), findsOneWidget);
    await tester.pumpWidget(_host());
    await tester.move(mouse, '查看', 80);
    await tester.pumpWidget(_host(items: [MenuItem(title: '替换')]));
    await tester.waitMs(200);
    expect(_label('图标'), findsNothing);
    await tester.pumpWidget(_host());
    await tester.move(mouse, '排序', 149);
    await tester.pumpWidget(Div());
    await tester.waitMs(300);
    expect(tester.takeException(), isNull);
  });

  testWidgets('关闭后释放显示时限，下一次点击展开不受旧时限影响', (tester) async {
    final mouse = await tester.mouse(
      intent: HoverIntent(openDelay: Duration(milliseconds: 40), showDuration: Duration(milliseconds: 80)),
    );
    await tester.move(mouse, '查看', 40);
    await tester.waitMs(79);
    expect(_label('图标'), findsOneWidget);
    await tester.waitMs(1);
    expect(_label('图标'), findsNothing);
    await tester.move(mouse, '排序', 40);
    expect(_label('日期'), findsOneWidget);
    await mouse.down(tester.getCenter(_label('排序')));
    await mouse.up();
    await tester.waitMs(100);
    expect(_label('日期'), findsOneWidget);
  });

  testWidgets('closeOnPress 只关闭悬停展开的分支，同一次松开不会重开', (tester) async {
    final mouse = await tester.mouse(intent: HoverIntent(closeOnPress: true));
    final point = tester.getCenter(_label('查看'));
    await tester.move(mouse, '查看', 150);
    expect(_label('图标'), findsOneWidget);
    await mouse.down(point);
    await tester.pump();
    expect(_label('图标'), findsNothing);
    await mouse.up();
    await tester.waitMs(300);
    expect(_label('图标'), findsNothing);
    await mouse.down(point);
    await mouse.up();
    await tester.pump();
    expect(_label('图标'), findsOneWidget);
  });

  testWidgets('禁止移出关闭时，未到期的等待仍取消，已展开的分支保留到同级切换', (tester) async {
    final mouse = await tester.mouse(intent: HoverIntent(closeOnExit: false));
    await tester.move(mouse, '查看', 120);
    await mouse.moveTo(Offset(400, 10));
    await tester.waitMs(300);
    expect(_label('图标'), findsNothing);
    await tester.move(mouse, '查看', 150);
    await mouse.moveTo(Offset(400, 10));
    await tester.waitMs(300);
    expect(_label('图标'), findsOneWidget);
    await tester.move(mouse, '刷新');
    expect(_label('图标'), findsNothing);
  });

  testWidgets('enterable 关闭时进入子面板也按关闭延迟计时', (tester) async {
    final mouse = await tester.mouse(intent: HoverIntent(enterable: false));
    await tester.move(mouse, '查看', 150);
    await tester.move(mouse, '列表', 99);
    expect(_label('图标'), findsOneWidget);
    await tester.waitMs(1);
    expect(_label('图标'), findsNothing);
  });

  testWidgets('禁用安全多边形时，经过间隙不会延长关闭时间', (tester) async {
    final mouse = await tester.mouse(intent: HoverIntent(safePolygon: false), gap: 24);
    await tester.move(mouse, '查看', 150);
    final edge = tester.getRect(find.byType(Menu).first).right;
    final y = tester.getCenter(_label('查看')).dy;
    await mouse.moveTo(Offset(edge + 4, y));
    await tester.waitMs(60);
    await mouse.moveTo(Offset(edge + 10, y));
    await tester.waitMs(40);
    expect(_label('图标'), findsNothing);
  });

  for (final left in [false, true]) {
    testWidgets('向${left ? '左' : '右'}穿过间隙进入子菜单，取消关闭，切换同级仍立即收起', (tester) async {
      final mouse = await tester.mouse(
        intent: HoverIntent(closeDelay: Duration(milliseconds: 80)),
        gap: 24,
        left: left,
      );
      await tester.move(mouse, '查看', 150);
      final rect = tester.getRect(find.byType(Menu).first);
      final edge = left ? rect.left : rect.right;
      final y = tester.getCenter(_label('查看')).dy;
      for (final dx in [4, 10, 16]) {
        await mouse.moveTo(Offset(edge + (left ? -dx : dx), y));
        await tester.waitMs(50);
        expect(_label('图标'), findsOneWidget);
      }
      await tester.move(mouse, '列表', 200);
      expect(_label('图标'), findsOneWidget);
      await tester.move(mouse, '排序');
      expect(_label('图标'), findsNothing);
      await tester.waitMs(150);
      expect(_label('日期'), findsOneWidget);
      await mouse.moveTo(Offset(400, 10));
      await tester.waitMs(79);
      expect(_label('日期'), findsOneWidget);
      await tester.waitMs(1);
      expect(_label('日期'), findsNothing);
    });
  }
}
