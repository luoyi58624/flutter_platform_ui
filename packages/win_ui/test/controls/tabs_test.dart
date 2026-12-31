import 'dart:ui' show SemanticsRole;

import 'package:core_widgets/cores.dart' as core show Div;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

void main() {
  Widget stage(Widget child, {double width = 630, double scale = 1}) {
    Components.instance = const WinComponents();
    return App(
      child: WidgetsApp(
        color: const Color(0xff0078d4),
        debugShowCheckedModeBanner: false,
        builder: (context, _) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: ThemeModeProvider(
            data: const ThemeModeData(brightness: .light),
            child: Center(
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      ),
    );
  }

  Finder tab(String label) => find.byWidgetPredicate(
    (w) => w is core.Div && w.semantics?.properties.role == SemanticsRole.tab && w.child == label,
  );

  testWidgets('横向内容条按需显示命令，滚轮向后滚动、键盘和外部定位共用同一视口', (t) async {
    final ctrl = GlobalKey<ScrollState>();
    Widget view(double width) => stage(
      WinScrollStrip(
        scrollKey: ctrl,
        label: '桌面',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [for (var i = 0; i < 4; i++) SizedBox(width: 123, height: 68, child: Center(child: Text('桌面 $i')))],
        ),
      ),
      width: width,
    );
    final next = find.byWidgetPredicate((w) => w is WinCommandButton && w.semanticLabel == '向后滚动桌面');
    await t.pumpWidget(view(295));
    await t.pumpAndSettle();
    expect(next.hitTestable(), findsOne);
    expect(ctrl.currentState!.viewportDimension, 247);
    await t.sendEventToBinding(
      PointerScrollEvent(position: t.getCenter(find.text('桌面 0')), scrollDelta: const Offset(0, 48)),
    );
    await t.pumpAndSettle();
    expect(ctrl.currentState!.offset, 48);
    final forward = t.widget<WinCommandButton>(next);
    ctrl.currentState!.jumpTo(66);
    await t.pump();
    expect(t.widget<WinCommandButton>(next), same(forward), reason: '中间滚动不重建翻页命令');
    await t.tap(next);
    await t.pumpAndSettle();
    expect(ctrl.currentState!.offset, greaterThan(200));
    expect(find.text('桌面 3').hitTestable(), findsOne);
    ctrl.currentState!.jumpTo(ctrl.currentState!.maxScrollExtent);
    await t.pump();
    expect(t.widget<WinCommandButton>(next).onPressed, isNull);
    ctrl.currentState!.jumpTo(0);
    await t.pumpWidget(view(492));
    await t.pumpAndSettle();
    expect(next, findsNothing);
    expect(find.text('桌面 0').hitTestable(), findsOne);
    expect(find.text('桌面 3').hitTestable(), findsOne);
  });

  testWidgets('条带换成等尺寸视口仍控制新内容，内层 SDK 改宽不触发条带尺寸回调', (t) async {
    final first = GlobalKey<ScrollState>(), second = GlobalKey<ScrollState>();
    final width = ValueNotifier(800.0);
    addTearDown(width.dispose);
    var calls = 0;
    Widget strip(GlobalKey<ScrollState> key) => stage(
      WinScrollStrip(
        scrollKey: key,
        onDimensions: () => calls++,
        child: SizedBox(
          width: 600,
          height: 60,
          child: ValueListenableBuilder(
            valueListenable: width,
            builder: (_, value, _) => SingleChildScrollView(
              scrollDirection: .horizontal,
              child: SizedBox(width: value),
            ),
          ),
        ),
      ),
      width: 250,
    );
    await t.pumpWidget(strip(first));
    await t.pumpAndSettle();
    expect(calls, isPositive);
    final count = calls;
    width.value = 1200;
    await t.pumpAndSettle();
    expect(calls, count);
    await t.pumpWidget(strip(second));
    await t.pumpAndSettle();
    expect(first.currentState, isNull);
    final next = find.byWidgetPredicate((w) => w is WinCommandButton && w.semanticLabel == '向后滚动内容');
    await t.tap(next);
    await t.pumpAndSettle();
    expect(second.currentState!.offset, greaterThan(0));
  });

  testWidgets('经典页签宽度按标题变化、下沿对齐，窄屏按键揭示末项并提交一次', (t) async {
    final changes = <int>[];
    Widget view(double width, double scale) => stage(
      WinTabs<int>(
        autofocus: true,
        onChanged: changes.add,
        tabs: const [
          TabItem(value: 0, label: '进程'),
          TabItem(value: 1, label: '性能', disabled: true),
          TabItem(value: 2, label: '应用历史记录'),
          TabItem(value: 3, label: '服务'),
        ],
      ),
      width: width,
      scale: scale,
    );
    await t.pumpWidget(view(620, 1));
    await t.pumpAndSettle();
    final first = t.getRect(tab('进程'));
    final long = t.getRect(tab('应用历史记录'));
    expect(long.width, greaterThan(first.width));
    expect(first.top, long.top - 2);
    expect(first.bottom, long.bottom);
    await t.tap(tab('性能'));
    await t.pumpAndSettle();
    expect(changes, isEmpty);
    await t.pumpWidget(view(166, 1.5));
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.end);
    await t.pumpAndSettle();
    expect(tab('服务').hitTestable(), findsOne);
    expect(changes, isEmpty);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(changes, [3]);
    expect(t.widget<core.Div>(tab('服务')).selected, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('溢出时才保留滚动箭头，手动滚动不切页且刷新不会跳回，恢复宽度收起', (t) async {
    final changes = <int>[];
    Widget view(double width) => stage(
      WinTabs<int>(
        onChanged: changes.add,
        tabs: [for (int i = 0; i < 9; ++i) TabItem(value: i, label: 'Page $i')],
      ),
      width: width,
    );
    final next = find.byWidgetPredicate((w) => w is WinCommandButton && w.semanticLabel == '向后滚动页签');
    final prev = find.byWidgetPredicate((w) => w is WinCommandButton && w.semanticLabel == '向前滚动页签');
    await t.pumpWidget(view(180));
    await t.pumpAndSettle();
    expect(next, findsOne);
    expect(t.widget<WinCommandButton>(prev).onPressed, isNull);
    for (int i = 0; i < 10 && t.widget<WinCommandButton>(next).onPressed != null; ++i) {
      await t.tap(next);
      await t.pumpAndSettle();
    }
    expect(t.widget<WinCommandButton>(next).onPressed, isNull);
    expect(tab('Page 8').hitTestable(), findsOne);
    expect(changes, isEmpty);
    await t.pumpWidget(view(180));
    await t.pumpAndSettle();
    expect(tab('Page 8').hitTestable(), findsOne);
    await t.tap(tab('Page 8'));
    await t.pumpAndSettle();
    expect(changes, [8]);
    await t.pumpWidget(view(790));
    await t.pumpAndSettle();
    expect(next, findsNothing);
    expect(tab('Page 0').hitTestable(), findsOne);
    expect(tab('Page 8').hitTestable(), findsOne);
  });

  testWidgets('标题栏和属性正文可分离，正文首次访问才创建，回到原页保留状态', (t) async {
    final one = GlobalKey(), two = GlobalKey();
    await t.pumpWidget(
      stage(
        WinTabs<String>(
          tabs: [
            TabItem(
              value: 'first',
              label: '常规',
              child: SizedBox(key: one, width: 40, height: 32),
            ),
            TabItem(
              value: 'next',
              label: '外观',
              child: SizedBox(key: two, width: 70, height: 42),
            ),
          ],
        ),
      ),
    );
    await t.pumpAndSettle();
    final context = one.currentContext;
    expect(context, isNotNull);
    expect(two.currentContext, isNull);
    await t.tap(tab('外观'));
    await t.pumpAndSettle();
    expect(two.currentContext, isNotNull);
    expect(find.byKey(one), findsNothing);
    await t.tap(tab('常规'));
    await t.pumpAndSettle();
    expect(one.currentContext, same(context));
    expect(t.takeException(), isNull);
  });
}
