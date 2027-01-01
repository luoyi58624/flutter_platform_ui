import 'package:core_widgets/base_widgets.dart' show Components;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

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
  builder: (_, _) => Overlay.wrap(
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

class _Desktop extends Components {
  @override
  MenuState createMenuState() => _DesktopMenu();
}

class _DesktopMenu extends MenuState {
  @override
  bool get desktop => true;
}

void main() {
  _Binding();
  setUp(() {
    final previous = Components.instance;
    addTearDown(() => Components.instance = previous);
    Components.instance = _Desktop();
  });
  testWidgets('RTL 悬停优先向左，贴边后继续沿实际展开方向级联，键盘逻辑不因翻转而改变', (tester) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    for (final edge in [false, true]) {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Overlay.wrap(
            child: Directionality(
              textDirection: .rtl,
              child: Div(
                style: Style(alignment: edge ? Alignment.centerLeft : Alignment.center),
                child: const Menu(
                  items: _items,
                  style: MenuStyle(style: Style(width: 140), submenuOffset: Offset(4, 0)),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.move(mouse, '查看', 400);
      await tester.pumpAndSettle();
      final menus = find.byType(Menu);
      expect(menus, findsNWidgets(2));
      final distance = edge ? 144 : -144;
      expect(tester.getCenter(menus.at(1)).dx - tester.getCenter(menus.first).dx, distance);
      await tester.move(mouse, '图标');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      _expectFocus('大图标');
      expect(tester.getCenter(menus.last).dx - tester.getCenter(menus.at(1)).dx, distance);
      for (final parent in ['图标', '查看']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        _expectFocus(parent);
      }
      expect(menus, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('默认进入即聚焦，各层悬停展开和同层失焦收起均为 400ms', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 399);
    _expectFocus('查看');
    expect(_label('图标'), findsNothing);
    await tester.waitMs(1);
    expect(_label('图标'), findsOneWidget);
    await tester.move(mouse, '图标', 399);
    expect(_label('大图标'), findsNothing);
    await tester.waitMs(1);
    expect(_label('大图标'), findsOneWidget);
    await tester.move(mouse, '列表', 399);
    _expectFocus('列表');
    expect(_label('大图标'), findsOneWidget);
    await tester.waitMs(1);
    expect(_label('大图标'), findsNothing);
    expect(_label('图标'), findsOneWidget);
  });

  testWidgets('快速掠过、原路折返均从最后进入开始计时，移出后不会补弹', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 100);
    await tester.move(mouse, '排序', 100);
    expect(_label('图标'), findsNothing);
    await tester.move(mouse, '查看', 399);
    expect(_label('日期'), findsNothing);
    expect(_label('图标'), findsNothing);
    await tester.waitMs(1);
    expect(_label('图标'), findsOneWidget);
    for (final target in ['刷新', '禁用']) {
      await tester.move(mouse, '排序', 399);
      if (target == '刷新') expect(_label('图标'), findsOneWidget);
      await tester.move(mouse, target, 500);
      expect(_label('图标'), findsNothing);
      expect(_label('日期'), findsNothing);
      expect(_label('隐藏'), findsNothing);
    }
    await tester.move(mouse, '查看', 399);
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
    await tester.waitMs(359);
    expect(find.byType(Menu), findsOneWidget);
    await tester.waitMs(1);
    expect(_label('日期'), findsOneWidget);
    expect(_label('图标'), findsNothing);
  });

  testWidgets('离开候选行到分割线也会取消等待，不依赖下一行取得焦点', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 399);
    final divider = (tester.getCenter(_label('刷新')) + tester.getCenter(_label('禁用'))) / 2;
    await mouse.moveTo(divider);
    await tester.waitMs(200);
    expect(_label('图标'), findsNothing);
  });

  testWidgets('行内移动超过普通弹窗的容差也不打断连续聚焦', (tester) async {
    final mouse = await tester.mouse(intent: HoverIntent(openDelay: Duration(milliseconds: 80), moveTolerance: 5));
    final origin = tester.getCenter(_label('查看'));
    await tester.move(mouse, '查看', 60);
    await mouse.moveTo(origin + Offset(4, 0));
    await tester.waitMs(10);
    await mouse.moveTo(origin + Offset(6, 0));
    await tester.waitMs(9);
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
    await tester.pump();
    await tester.waitMs(500);
    expect(_label('图标'), findsNothing);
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
    await tester.move(mouse, '排序', 399);
    _expectFocus('排序');
    expect(_label('图标'), findsOneWidget);
    expect(_label('日期'), findsNothing);
    await tester.waitMs(1);
    expect(_label('图标'), findsNothing);
    expect(_label('日期'), findsOneWidget);
  });

  testWidgets('切回父面板时取消子面板内的待展开任务', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 400);
    await tester.move(mouse, '图标', 399);
    await tester.move(mouse, '排序', 399);
    expect(_label('图标'), findsOneWidget);
    expect(_label('大图标'), findsNothing);
    await tester.waitMs(1);
    expect(_label('图标'), findsNothing);
    expect(_label('大图标'), findsNothing);
    expect(_label('日期'), findsOneWidget);
  });

  testWidgets('按住父项超过延迟也不抢先展开，松开后不重复挂载', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 100);
    await mouse.down(tester.getCenter(_label('查看')));
    await tester.waitMs(500);
    expect(_label('图标'), findsNothing);
    await mouse.up();
    await tester.pump();
    final child = tester.element(_label('图标'));
    await tester.waitMs(300);
    expect(tester.element(_label('图标')), same(child));
  });

  for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.arrowRight]) {
    testWidgets('等待时按 ${key.keyLabel} 只进入一级，键盘逐级返回后不会重新弹出', (tester) async {
      final mouse = await tester.mouse();
      await tester.move(mouse, '查看', 50);
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      _expectFocus('图标');
      await tester.waitMs(800);
      expect(_label('大图标'), findsNothing);
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      _expectFocus('大图标');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      _expectFocus('图标');
      await tester.waitMs(800);
      expect(_label('大图标'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      _expectFocus('查看');
      expect(_label('图标'), findsNothing);
      await tester.waitMs(500);
      expect(_label('图标'), findsNothing);
    });
  }

  testWidgets('悬停中用方向键换行取消展开，鼠标可接管已有焦点且从头计时', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 399);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.waitMs(800);
    _expectFocus('排序');
    expect(_label('图标'), findsNothing);
    expect(_label('日期'), findsNothing);
    await tester.move(mouse, '排序', 399);
    expect(_label('日期'), findsNothing);
    await tester.waitMs(1);
    expect(_label('日期'), findsOneWidget);
  });

  testWidgets('修改配置、移除候选行和销毁面板会撤销等待', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 380);
    await tester.pumpWidget(_host(intent: HoverIntent(openDelay: Duration.zero)));
    await tester.waitMs(200);
    expect(_label('图标'), findsNothing);
    await tester.move(mouse, '排序');
    expect(_label('日期'), findsOneWidget);
    await tester.pumpWidget(_host());
    await tester.move(mouse, '查看', 380);
    await tester.pumpWidget(_host(items: [MenuItem(title: '替换')]));
    await tester.waitMs(200);
    expect(_label('图标'), findsNothing);
    await tester.pumpWidget(_host());
    await tester.move(mouse, '排序', 399);
    await tester.pumpWidget(Div());
    await tester.waitMs(300);
    expect(tester.takeException(), isNull);
  });

  testWidgets('回到原行或进入原子菜单可撤销收起，同时撤销新行的展开', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 400);
    final child = tester.element(_label('图标'));
    for (final target in ['查看', '列表']) {
      await tester.move(mouse, '排序', 399);
      _expectFocus('排序');
      await tester.move(mouse, target, 800);
      _expectFocus(target);
      expect(tester.element(_label('图标')), same(child));
      expect(_label('日期'), findsNothing);
    }
  });

  testWidgets('openDelay 更短时直接换分支，旧 closeDelay 到期不会误关新面板', (tester) async {
    final mouse = await tester.mouse(
      intent: HoverIntent(openDelay: Duration(milliseconds: 100), closeDelay: Duration(milliseconds: 240)),
    );
    await tester.move(mouse, '查看', 100);
    await tester.move(mouse, '图标', 100);
    await tester.move(mouse, '排序', 99);
    expect(_label('大图标'), findsOneWidget);
    await tester.waitMs(1);
    expect(_label('大图标'), findsNothing);
    expect(_label('图标'), findsNothing);
    expect(_label('日期'), findsOneWidget);
    await tester.waitMs(500);
    expect(_label('日期'), findsOneWidget);
  });

  for (final closeMs in [0, 80]) {
    testWidgets('closeDelay=$closeMs 比 openDelay 短，旧面板收起不取消新候选', (tester) async {
      final mouse = await tester.mouse(
        intent: HoverIntent(closeDelay: Duration(milliseconds: closeMs)),
      );
      await tester.move(mouse, '查看', 150);
      await tester.move(mouse, '排序', closeMs);
      expect(_label('图标'), findsNothing);
      expect(_label('日期'), findsNothing);
      await tester.waitMs(149 - closeMs);
      expect(_label('日期'), findsNothing);
      await tester.waitMs(1);
      expect(_label('日期'), findsOneWidget);
    });
  }

  testWidgets('跨过多个同级项只从首次失焦计时，最后的悬停候选独立等待', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 400);
    await tester.move(mouse, '刷新', 300);
    await tester.move(mouse, '排序', 99);
    expect(_label('图标'), findsOneWidget);
    await tester.waitMs(1);
    expect(_label('图标'), findsNothing);
    await tester.waitMs(299);
    expect(_label('日期'), findsNothing);
    await tester.waitMs(1);
    expect(_label('日期'), findsOneWidget);
  });

  testWidgets('上下键和 Tab 正反向遍历只移动焦点，停留不展开', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    for (final (key, shift, title) in [
      (LogicalKeyboardKey.arrowDown, false, '查看'),
      (LogicalKeyboardKey.arrowDown, false, '排序'),
      (LogicalKeyboardKey.arrowUp, false, '查看'),
      (LogicalKeyboardKey.tab, false, '排序'),
      (LogicalKeyboardKey.tab, true, '查看'),
    ]) {
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      await tester.waitMs(800);
      _expectFocus(title);
      expect(find.byType(Menu), findsOneWidget, reason: 'shift=$shift, key=$key');
    }
  });

  testWidgets('即使悬停延迟为零，自动聚焦和程序换焦也不展开', (tester) async {
    await tester.pumpWidget(
      _host(
        intent: HoverIntent(openDelay: Duration.zero),
        items: [
          MenuItem(title: '查看', autofocus: true, children: _items.first.children),
          _items[1],
        ],
      ),
    );
    await tester.pumpAndSettle();
    _expectFocus('查看');
    expect(find.byType(Menu), findsOneWidget);
    FocusManager.instance.primaryFocus!.nextFocus();
    await tester.pumpAndSettle();
    _expectFocus('排序');
    expect(find.byType(Menu), findsOneWidget);
  });

  testWidgets('只有一项时 Tab 循环回原行，没有失焦事件也要取消悬停等待', (tester) async {
    await tester.pumpWidget(_host(items: [_items.first]));
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await tester.move(mouse, '查看', 399);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    _expectFocus('查看');
    await tester.waitMs(800);
    expect(_label('图标'), findsNothing);
    await mouse.moveBy(Offset(1, 0));
    await tester.waitMs(400);
    expect(_label('图标'), findsOneWidget);
  });

  testWidgets('键盘展开时静止指针不触发悬停，真实移动后才接管子面板', (tester) async {
    final mouse = await tester.mouse();
    final point = Offset(tester.getRect(find.byType(Menu)).right + 20, tester.getCenter(_label('查看')).dy);
    await mouse.moveTo(point);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(Menu).last).contains(point), isTrue);
    await tester.waitMs(800);
    _expectFocus('图标');
    expect(_label('大图标'), findsNothing);
    await mouse.moveBy(Offset(2, 0));
    await tester.waitMs(399);
    expect(_label('大图标'), findsNothing);
    await tester.waitMs(1);
    expect(_label('大图标'), findsOneWidget);
  });

  testWidgets('鼠标已展开时键盘移焦仍延迟关闭旧分支，但不展开新分支', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 400);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    _expectFocus('排序');
    await tester.waitMs(399);
    expect(_label('图标'), findsOneWidget);
    expect(_label('日期'), findsNothing);
    await tester.waitMs(1);
    expect(_label('图标'), findsNothing);
    await tester.waitMs(500);
    expect(_label('日期'), findsNothing);
  });

  testWidgets('显式释放焦点也会延迟收起，不依赖鼠标移入另一行', (tester) async {
    final mouse = await tester.mouse();
    await tester.move(mouse, '查看', 400);
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();
    await tester.waitMs(399);
    expect(_label('图标'), findsOneWidget);
    await tester.waitMs(1);
    expect(_label('图标'), findsNothing);
  });

  testWidgets('普通弹窗的移出、显示时限和重复按下策略不能绕过菜单焦点', (tester) async {
    final mouse = await tester.mouse(
      intent: HoverIntent(
        closeOnPress: true,
        enterable: false,
        safePolygon: false,
        showDuration: Duration(milliseconds: 80),
      ),
    );
    await tester.move(mouse, '查看', 150);
    final child = tester.element(_label('图标'));
    await mouse.down(tester.getCenter(_label('查看')));
    await tester.pump();
    expect(tester.element(_label('图标')), same(child));
    await mouse.up();
    await tester.move(mouse, '列表', 500);
    await mouse.moveTo(Offset(400, 10));
    await tester.waitMs(500);
    expect(tester.element(_label('图标')), same(child));
    await tester.move(mouse, '刷新', 100);
    expect(_label('图标'), findsNothing);
  });

  testWidgets('独立根：子菜单间隙内拐走，未再命中任何行也能结束保护', (tester) async {
    await tester.pumpWidget(EventEngin.root(child: _host(gap: 24)));
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: .mouse);
    addTearDown(mouse.removePointer);
    await tester.move(mouse, '查看', 400);
    final rect = tester.getRect(find.byType(Menu).first);
    final x = rect.right + 8;
    await mouse.moveTo(Offset(x, tester.getCenter(_label('查看')).dy));
    await tester.waitMs(500);
    expect(_label('图标'), findsOneWidget);
    await mouse.moveTo(Offset(x, rect.top - 40));
    await tester.pump();
    await tester.waitMs(500);
    expect(_label('图标'), findsNothing);
  });

  for (final left in [false, true]) {
    testWidgets('向${left ? '左' : '右'}跨过 24 像素间隙进入子菜单，仅在祖先同级换焦后才计时', (tester) async {
      final mouse = await tester.mouse(
        intent: HoverIntent(closeDelay: Duration(milliseconds: 80), closeOnExit: false, safePolygon: false),
        gap: 24,
        left: left,
      );
      await tester.move(mouse, '查看', 150);
      final rect = tester.getRect(find.byType(Menu).first);
      final edge = left ? rect.left : rect.right;
      final y = tester.getCenter(_label('查看')).dy;
      for (final dx in [4, 10, 16]) {
        await mouse.moveTo(Offset(edge + (left ? -dx : dx), y));
        await tester.waitMs(200);
        expect(_label('图标'), findsOneWidget);
      }
      await tester.move(mouse, '列表', 200);
      _expectFocus('列表');
      await tester.move(mouse, '排序', 79);
      expect(_label('图标'), findsOneWidget);
      await tester.waitMs(1);
      expect(_label('图标'), findsNothing);
    });
  }
}
