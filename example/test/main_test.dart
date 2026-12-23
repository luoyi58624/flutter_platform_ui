import 'dart:ui' show SemanticsRole;

import 'package:base_ui/base_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderImage;
import 'package:flutter_test/flutter_test.dart';

import 'src/win/test_app.dart';

void main() {
  testWidgets('在 Windows 示例中逐帧移动鼠标，跨行进入子菜单并返回切换分支', (tester) async {
    tester.view.devicePixelRatio = 1.75;
    tester.view.physicalSize = const Size(2216, 1196);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(winTestApp());
    var point = const Offset(70, 50);
    final mouse = await tester.startGesture(
      point,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    addTearDown(mouse.removePointer);
    await mouse.up();
    await tester.pumpAndSettle();
    Finder row(String title) => find.ancestor(
      of: find.byWidgetPredicate((w) => w is ElView && w.child == title),
      matching: find.byWidgetPredicate(
        (w) =>
            w is ElView &&
            w.semantics?.properties.role == SemanticsRole.menuItem,
      ),
    );
    Future<void> move(String title, int steps) async {
      final target = tester.getCenter(row(title));
      for (var i = 1; i <= steps; i++) {
        await mouse.moveTo(Offset.lerp(point, target, i / steps)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      point = target;
      expect(
        tester
            .renderObject<ElRenderView>(row(title))
            .committedResolvedStyle
            .box
            .bgColor,
        const Color(0xffffffff),
        reason: title,
      );
    }

    await move('查看', 12);
    await tester.pump(ElMenu.defaultHoverIntent.openDelay);
    await move('小图标', 40);
    await move('排序方式', 10);
    expect(row('小图标'), findsNothing);
    await tester.pump(ElMenu.defaultHoverIntent.openDelay);
    await move('修改日期', 40);
    await move('新建', 26);
    expect(row('修改日期'), findsNothing);
    await tester.pump(ElMenu.defaultHoverIntent.openDelay);
    await move('文件夹', 16);
    await tester.tapAt(point, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(row('文件夹'), findsNothing);
    expect(row('查看'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('紧凑菜单与标准菜单均可展开并选择子菜单', (tester) async {
    await tester.pumpWidget(winTestApp());
    final toggle = find.bySemanticsLabel('使用紧凑菜单');
    expect(find.byType(ElContextMenu), findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byType(ElContextMenu), findsNothing);

    await tester.tapAt(
      const Offset(40, 40),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    Finder title(String text) =>
        find.byWidgetPredicate((w) => w is ElText && w.data == text);
    expect(
      find.byWidgetPredicate((w) => w is ElView && w.child == 'Ctrl+Z'),
      findsOneWidget,
    );
    expect(
      tester.widget<ElMenu>(find.byType(ElMenu)).style.itemStyle?.minHeight,
      20,
    );
    await tester.tapAt(tester.getCenter(title('粘贴')));
    await tester.pumpAndSettle();
    expect(title('排序方式'), findsOneWidget);
    await tester.tap(title('排序方式'));
    await tester.pumpAndSettle();
    expect(title('修改日期'), findsOneWidget);
    await tester.tap(title('名称'));
    await tester.pumpAndSettle();
    expect(title('修改日期'), findsNothing);
    expect(title('排序方式'), findsNothing);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byType(ElContextMenu), findsOneWidget);
    await tester.tapAt(
      const Offset(40, 40),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('排序方式'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('修改日期'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('名称'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('排序方式'), findsNothing);
    expect(find.bySemanticsLabel('修改日期'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('Windows 示例菜单的十个前缀均能从资源包加载', (tester) async {
    await tester.pumpWidget(winTestApp());
    final menu = find.byType(ElContextMenu);
    final items = tester.widget<ElContextMenu>(menu).menus!;
    final icons = items.map((item) => item.leading).whereType<ElImageView>();
    expect(icons, hasLength(10));
    await tester.runAsync(() async {
      for (final icon in icons) {
        await ElImageView.preload(
          icon.src!,
          size: const Size.square(16),
          devicePixelRatio: tester.view.devicePixelRatio,
          fit: icon.fit!,
        );
      }
    });
    await tester.tapAt(
      Offset(40, 40),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    final images = find.descendant(
      of: find.byType(ElMenu),
      matching: find.byType(ElImageView),
    );
    expect(images, findsNWidgets(10));
    for (final image in tester.renderObjectList<RenderImage>(images)) {
      expect(image.image, isNotNull);
      expect(image.size, const Size.square(16));
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
