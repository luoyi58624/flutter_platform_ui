import 'package:core_widgets/base_widgets.dart' show AppBar, Divider, ListTile;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  Finder row(String text) => find.ancestor(of: label(text), matching: find.byType(ListTile));

  testWidgets('手机首页组内紧排，分割线从标题起笔，组间留白', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();

    final first = tester.getRect(row('打开测试页面'));
    final divider = tester.getRect(find.byType(Divider).first);
    expect(first.left, 16);
    expect(first.height, 52);
    expect(first.bottom, tester.getTopLeft(row('大肥鱼 UI')).dy);
    expect(divider.left, tester.getTopLeft(label('打开测试页面')).dx);
    expect(divider.right, first.right - 16);
    expect(tester.getTopLeft(row('抽屉')).dy - tester.getBottomLeft(row('右键菜单')).dy, 16);
    expect(label('VirtualList.builder'), findsNothing);
    expect(tester.getSize(row('虚拟滚动 - 文本选中')).height, first.height);
  });

  testWidgets('Base UI 首页首尾留白随内容滚动，卡片可命中到顶栏下沿和屏幕底部', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();

    final first = row('打开测试页面'), last = row('标签');
    final bar = find.byType(AppBar);
    final top = tester.getRect(bar).bottom;
    final bottom = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    final scroll = Scroll.of(tester.element(first));
    expect(tester.getRect(first).top, top + 16);

    // 固定 Padding 同样会移动行的坐标，却会裁掉靠近边界的 16 像素；在这段区域内实际命中。
    scroll.jumpTo(16);
    await tester.pump();
    expect(tester.getRect(bar).bottom, top);
    expect(tester.getRect(first).top, top);
    expect(first.hitTestable(at: const .new(0, -.8)), findsOneWidget);

    scroll.jumpTo(scroll.maxScrollExtent - 16);
    await tester.pump();
    expect(tester.getRect(last).bottom, bottom);
    expect(last.hitTestable(at: const .new(0, .8)), findsOneWidget);

    await scroll.scrollToEnd();
    await tester.pump();
    expect(tester.getRect(last).bottom, bottom - 16);
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(label('恢复全部'), findsOneWidget);
  });

  testWidgets('按住行尾空白时只有当前行渐入按压色，取消时渐出', (tester) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    expect(label('Drawer.show'), findsOneWidget);

    Color? background(String title) => tester.renderObject<RenderDiv>(row(title)).committedResolvedStyle.box.bgColor;
    final initial = background('按钮');
    final edge = tester.getRect(row('按钮')).centerRight - const .new(5, 0);
    final touch = await tester.startGesture(edge);
    await tester.pump(const .new(milliseconds: 80));
    expect(background('按钮'), initial);
    await tester.pump(const .new(milliseconds: 20));
    await tester.pump(const .new(milliseconds: 75));
    expect(background('按钮')!.a, inExclusiveRange(0, 1));
    await tester.pump(const .new(milliseconds: 75));
    expect(background('按钮'), const Color(0xffe0e0e0));
    expect(background('IDE 面板'), initial);
    expect(background('右键菜单'), initial);
    await touch.cancel();
    await tester.pump();
    await tester.pump(const .new(milliseconds: 75));
    expect(background('按钮')!.a, inExclusiveRange(0, 1));
    await tester.pump(const .new(milliseconds: 75));
    expect(background('按钮'), initial);
    expect(label('Base UI'), findsOneWidget);
  });
}
