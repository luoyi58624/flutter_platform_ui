import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

void main() {
  Widget host(Widget child) {
    Components.instance = const WinComponents();
    return App(
      child: WidgetsApp(
        color: const Color(0xff0078d4),
        debugShowCheckedModeBanner: false,
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        builder: (_, navigator) => ThemeModeProvider(
          data: const .new(brightness: .light),
          child: navigator!,
        ),
        home: Center(child: child),
      ),
    );
  }

  testWidgets('任务栏固定首尾，图标可键盘激活，应用列表挤压后可横向滚动', (tester) async {
    final events = <String>[];
    Widget task(String label) => WinTaskButton(
      key: ValueKey(label),
      label: label,
      onPressed: () => events.add(label),
      child: const WinIcon(.taskView),
    );
    final scroll = GlobalKey<ScrollState>();
    await tester.pumpWidget(
      host(
        SizedBox(
          width: 320,
          child: WinTaskbar(
            scrollKey: scroll,
            leading: task('开始'),
            trailing: task('通知'),
            tasks: [for (var i = 0; i < 20; i++) task('应用$i')],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final start = find.byKey(const ValueKey('开始')), end = find.byKey(const ValueKey('通知'));
    final left = tester.getRect(start), right = tester.getRect(end);
    expect(left.size, const Size(48, 40));
    expect(right.right - left.left, 320);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(events, ['开始']);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(events.length, 2);
    scroll.currentState!.jumpTo(scroll.currentState!.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(tester.getRect(start), left);
    expect(tester.getRect(end), right);
    await tester.tap(find.byKey(const ValueKey('应用19')));
    await tester.pumpAndSettle();
    expect(events.last, '应用19');
  });

  testWidgets('任务栏四边停靠与多行折叠按原方向绘制；只有图标外的空白区启动移动', (t) async {
    final events = <String>[];
    Finder key(String name) => find.byKey(ValueKey(name));
    Widget button(String label) => WinTaskButton(
      key: ValueKey(label),
      label: label,
      onPressed: () => events.add(label),
      running: true,
      grouped: true,
      child: const WinIcon(.settings),
    );
    Widget view(WinTaskbarEdge edge, int lanes, {int count = 3}) => host(
      SizedBox(
        width: edge.vertical ? null : 540,
        height: edge.vertical ? 480 : null,
        child: WinTaskbar(
          edge: edge,
          lanes: lanes,
          leading: button('开始'),
          trailing: button('结束'),
          tasks: [for (var i = 0; i < count; i++) button('应用$i')],
          background: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => events.add('空白')),
        ),
      ),
    );
    for (final edge in WinTaskbarEdge.values) {
      await t.pumpWidget(view(edge, 2));
      await t.pumpAndSettle();
      final a = t.getRect(key('应用0')), b = t.getRect(key('应用1')), c = t.getRect(key('应用2'));
      expect(a.size, edge.vertical ? const Size(62, 40) : const Size(48, 40));
      expect(b.topLeft, edge.vertical ? a.topRight : a.bottomLeft);
      expect(c.topLeft, edge.vertical ? a.bottomLeft : a.topRight);
      await t.tap(key('应用1'));
      await t.tapAt(t.getCenter(find.byType(WinTaskbar)));
      await t.pumpAndSettle();
      expect(events, ['应用1', '空白']);
      events.clear();
    }
    await t.pumpWidget(view(.right, 1, count: 15));
    await t.pumpAndSettle();
    final more = find.byWidgetPredicate((w) => w is WinCommandButton && w.semanticLabel == '向下滚动任务栏');
    await t.tap(more);
    await t.pumpAndSettle();
    await t.tap(key('应用14'));
    await t.pumpAndSettle();
    expect(events, ['应用14']);
    expect(t.takeException(), isNull);
  });

  testWidgets('音量滑块在指针、键盘和禁用状态下共用数值约束', (tester) async {
    double volume = 20;
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget slider(bool enabled) => host(
      SizedBox(
        width: 224,
        child: Slider<double>(
          value: volume,
          focusNode: node,
          step: 5,
          disabled: !enabled,
          onChanged: (v) => volume = v,
        ),
      ),
    );
    await tester.pumpWidget(slider(true));
    await tester.pumpAndSettle();
    final track = tester.getRect(find.byType(Slider<double>));
    await tester.tapAt(track.center);
    await tester.pumpAndSettle();
    expect(volume, 50);
    await tester.pumpWidget(slider(true));
    node.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(volume, 55);
    await tester.pumpWidget(slider(false));
    await tester.pumpAndSettle();
    await tester.tapAt(track.centerLeft + const Offset(30, 0));
    await tester.pumpAndSettle();
    expect(volume, 55);
  });

  testWidgets('所有系统图标在 16 像素下都有可见笔画且不会漏到相邻网格', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      host(
        RepaintBoundary(
          key: key,
          child: SizedBox(
            width: 400,
            child: Wrap(
              children: [
                for (final symbol in WinSymbol.values)
                  Padding(
                    padding: const EdgeInsets.all(2),
                    child: WinIcon(symbol, color: const Color(0xff000000)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final node = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await tester.runAsync(() => node.toImage());
    final bytes = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.rawRgba));
    image!.dispose();
    for (final icon in WinSymbol.values) {
      var pixels = 0;
      final x = icon.index % 20 * 20, y = icon.index ~/ 20 * 20;
      for (var row = 0; row < 20; row++) {
        for (var col = 0; col < 20; col++) {
          final alpha = bytes!.getUint8(((row + y) * 400 + x + col) * 4 + 3);
          if (alpha > 35) pixels++;
          if (row == 0 || row == 19 || col == 0 || col == 19) expect(alpha, 0, reason: icon.name);
        }
      }
      expect(pixels, greaterThanOrEqualTo(10), reason: icon.name);
    }
  });
}
