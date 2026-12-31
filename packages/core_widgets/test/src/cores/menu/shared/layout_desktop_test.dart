import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import 'layout_scene.dart';

void main() {
  const style = MenuStyle(
    style: Style(width: 160),
    itemStyle: Style(height: 30),
    submenuOffset: Offset(6, 0),
    dividerStyle: Style(height: 8, margin: EdgeInsets.zero),
  );
  const items = [
    MenuItem(title: '根命令'),
    MenuItem(
      title: '打开方式',
      submenuStyle: MenuStyle(style: Style(width: 140, padding: EdgeInsets.all(8))),
      children: [
        MenuItem(title: '预览'),
        MenuItem(
          title: '更多应用',
          submenuStyle: MenuStyle(style: Style(width: 180, padding: EdgeInsets.all(4))),
          children: [
            MenuItem(title: '浏览器'),
            MenuItem(
              title: '设计工具',
              submenuStyle: MenuStyle(style: Style(width: 124, padding: EdgeInsets.all(9))),
              children: [
                MenuItem(title: 'Figma'),
                MenuItem(title: 'Sketch'),
              ],
            ),
          ],
        ),
      ],
    ),
    MenuItem.divider(),
    MenuItem(title: '不可用', disabled: true),
    MenuItem(
      title: '另一个分支',
      children: [MenuItem(title: '新命令')],
    ),
  ];
  const path = ['打开方式', '更多应用', '设计工具'];
  const firstRows = ['预览', '浏览器', 'Figma'];
  const widths = [140.0, 180.0, 124.0];
  const screen = Size(1000, 600);
  const viewport = Rect.fromLTRB(28, 34, 958, 552);

  for (final (direction, point, sides) in const [
    (TextDirection.ltr, Offset(54, 72), [AxisDirection.right, AxisDirection.right, AxisDirection.right]),
    (TextDirection.rtl, Offset(940, 72), [AxisDirection.left, AxisDirection.left, AxisDirection.left]),
    // 第一层还能向右展开，第二层右侧不足，第三层应继续沿用翻转后的实际方向。
    (TextDirection.ltr, Offset(510, 72), [AxisDirection.right, AxisDirection.left, AxisDirection.left]),
  ]) {
    testWidgets('四级级联 ${direction.name} $point：逐层核对方向、间距、首行对齐和返回位置', (tester) async {
      final scene = MenuScene(tester, screen);
      await scene.mount(direction: direction, items: items, style: style);
      await scene.open(point);
      final frames = [scene.panel(0)];
      for (var i = 0; i < path.length; i++) {
        final anchor = scene.line(path[i]);
        final parent = scene.panel(i);
        await scene.tap(path[i], i + 2);
        final child = scene.panel(i + 1);
        final geometry = scene.geometry(i + 1);
        expect(geometry.direction, sides[i], reason: path[i]);
        scene.expectRect(child, geometry.panelRect, path[i]);
        expect(child.width, widths[i]);
        final gap = sides[i] == AxisDirection.left ? parent.left - child.right : child.left - parent.right;
        expect(gap, closeTo(6, .01), reason: path[i]);
        expect(scene.line(firstRows[i]).top, closeTo(anchor.top, .01), reason: path[i]);
        frames.add(child);
        scene.expectInside(viewport);
      }
      for (var count = 3; count > 0; count--) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(scene.panels, findsNWidgets(count));
        for (var i = 0; i < count; i++) {
          scene.expectRect(scene.panel(i), frames[i], '返回第 $count 层后第 ${i + 1} 层位置漂移');
        }
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  }

  for (final left in [false, true]) {
    testWidgets('子菜单向${left ? '左' : '右'}：仅通向子面板的一侧保焦，其余三边先失焦后收起', (tester) async {
      final scene = MenuScene(tester, screen);
      await scene.mount(
        direction: TextDirection.ltr,
        style: style,
        items: const [
          MenuItem(
            title: '查看',
            children: [
              MenuItem(title: '图标'),
              MenuItem(title: '列表'),
            ],
          ),
        ],
      );
      await scene.open(Offset(left ? 940 : 54, 240));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      final root = scene.panel(0);
      final row = scene.row('查看');
      final anchor = scene.line('查看').center;
      final gap = Offset(left ? root.left - 3 : root.right + 3, anchor.dy);
      Future<void> move(Offset position, int ms) async {
        await mouse.moveTo(position);
        await tester.pump();
        await tester.pump(Duration(milliseconds: ms));
      }

      for (final (exit, viaGap) in [
        (root.topCenter - const Offset(0, 8), false),
        (root.bottomCenter + const Offset(0, 8), false),
        (Offset(left ? root.right + 8 : root.left - 8, anchor.dy), false),
        (gap + const Offset(0, 100), true),
      ]) {
        await move(anchor, 400);
        expect(scene.panels, findsNWidgets(2));
        if (viaGap) await move(gap, 30);
        await move(exit, 399);
        expect(FocusManager.instance.primaryFocus?.context, isNot(tester.element(row)), reason: '从 $exit 离开');
        expect(tester.widget<Div>(row).selected, isFalse);
        expect(scene.panels, findsNWidgets(2));
        await tester.pump(const Duration(milliseconds: 1));
        expect(scene.panels, findsOneWidget);
      }
      await move(anchor, 400);
      await move(gap, 100);
      expect(FocusManager.instance.primaryFocus?.context, tester.element(row));
      await move(scene.line('列表').center, 500);
      // 已经进入子面板，从子面板离开只清掉子项焦点，不再反向释放父行。
      await move(const Offset(490, 505), 500);
      expect(tester.widget<Div>(row).selected, isTrue);
      expect(scene.panels, findsNWidgets(2));
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('底部向${left ? '左' : '右'}展开长列表：上移避让、保持水平间距且不移动父菜单', (tester) async {
      final scene = MenuScene(tester, screen);
      await scene.mount(
        direction: left ? TextDirection.rtl : TextDirection.ltr,
        style: style,
        items: [
          const MenuItem(title: '上一个'),
          MenuItem(
            title: '展开',
            children: [for (var i = 0; i < 12; i++) MenuItem(title: '命令 $i')],
          ),
        ],
      );
      await scene.open(left ? viewport.bottomRight : viewport.bottomLeft);
      final root = scene.panel(0);
      expect(root.bottom, viewport.bottom);
      final anchor = scene.line('展开');
      await scene.tap('展开', 2);
      final child = scene.panel(1);
      scene.expectRect(scene.panel(0), root, '底部展开不能挤走父菜单');
      expect(child.bottom, viewport.bottom);
      expect(child.top, lessThan(root.top));
      expect(left ? root.left - child.right : child.left - root.right, closeTo(6, .01));
      expect(scene.line('命令 11').center.dy, closeTo(anchor.center.dy, .01));
      expect(scene.label('命令 11').hitTestable(), findsOneWidget);
      scene.expectInside(viewport);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('向${left ? '左' : '右'}四级悬停：空隙和无焦点区域不收起，祖先同层换焦只剪掉旧分支', (tester) async {
      final scene = MenuScene(tester, screen);
      await scene.mount(direction: TextDirection.ltr, items: items, style: style);
      await scene.open(Offset(left ? 940 : 54, 72));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);

      Future<void> move(Offset point, int count, String reason) async {
        await mouse.moveTo(point);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        expect(scene.panels, findsNWidgets(count), reason: reason);
      }

      for (var i = 0; i < path.length; i++) {
        final title = path[i];
        final trigger = scene.line(title);
        await move(trigger.center, i + 2, title);
        final parent = scene.panel(i);
        final gap = Offset(left ? parent.left - 3 : parent.right + 3, trigger.center.dy);
        await move(gap, i + 2, '在第 ${i + 1} 道间隙停留不应收起');
        expect(FocusManager.instance.primaryFocus?.context, tester.element(scene.row(title)));
      }
      await move(scene.line('Figma').center, 4, '子孙命令拿到焦点');
      final leaf = tester.element(scene.label('Figma'));
      await move(const Offset(490, 505), 4, '外部空白');
      await move(tester.getCenter(scene.label('不可用')), 4, '祖先面板禁用项');
      await move(Offset(scene.line('打开方式').center.dx, scene.line('打开方式').bottom + 4), 4, '分割线');
      await move(scene.line('打开方式').center, 4, '回到原触发行');
      expect(tester.element(scene.label('Figma')), same(leaf));
      final command = DivElement.from(tester.renderObject(scene.row('根命令')))!.focusNode!;
      command.canRequestFocus = false;
      command.requestFocus();
      await tester.pump(const Duration(milliseconds: 800));
      expect(scene.panels, findsNWidgets(4), reason: '焦点请求被拒绝');
      command.canRequestFocus = true;
      await move(scene.line('打开方式').center, 4, '回到原触发行');
      await mouse.moveTo(scene.line('根命令').center);
      await tester.pump();
      expect(command.hasPrimaryFocus, isTrue);
      expect(tester.widget<Div>(scene.row('打开方式')).selected, isFalse, reason: '失焦后旧行不能与新行同时高亮');
      await tester.pump(const Duration(milliseconds: 399));
      expect(scene.panels, findsNWidgets(4));
      await move(scene.line('Sketch').center, 4, '在关闭期限内直接移回第四级');
      expect(tester.element(scene.label('Figma')), same(leaf));
      for (final title in path) {
        expect(tester.widget<Div>(scene.row(title)).selected, isTrue, reason: '恢复整条路径上的 $title 高亮');
      }
      await move(scene.line('浏览器').center, 3, '第三级切换');
      expect(scene.label('Figma'), findsNothing);
      await move(scene.line('预览').center, 2, '第二级切换');
      await move(scene.line('根命令').center, 1, '第一级切换');
      await mouse.down(const Offset(490, 505));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(scene.panels, findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  }
}
