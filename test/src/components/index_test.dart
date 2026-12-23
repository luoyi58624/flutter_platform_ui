import 'package:base_ui/base_ui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter_test/flutter_test.dart';

class _Components extends ElComponents {
  const _Components(this.isDesktop);

  @override
  final bool isDesktop;
}

void main() {
  for (final platform in [TargetPlatform.windows, TargetPlatform.android]) {
    final windows = platform == TargetPlatform.windows;
    final desktopStyle = !windows;
    testWidgets('覆写 isDesktop 为 $desktopStyle 后仍按输入设备触发菜单，选区入口跟随运行平台', (tester) async {
      final components = _Components(desktopStyle);
      expect(ElComponents().isDesktop, windows);
      expect(components.icons, desktopStyle ? isA<ElDesktopPlatformIcons>() : isA<ElMobilePlatformIcons>());

      Future<ElPopup> buildMenu([Set<ElPopupTrigger>? triggers]) async {
        await tester.pumpWidget(
          WidgetsApp(
            color: Color(0xffffffff),
            builder: (_, _) => ElComponentProvider(
              components: components,
              child: Overlay.wrap(
                child: ElContextMenu(
                  triggers: triggers,
                  menus: [ElMenuItem(title: '复制')],
                  child: ElView(style: ElStyle(bgColor: Color(0xff409eff))),
                ),
              ),
            ),
          ),
        );
        return tester.widget<ElPopup>(find.byType(ElPopup));
      }

      final popup = await buildMenu();
      expect(popup.triggers, {ElPopupTrigger.rightClick, ElPopupTrigger.longPress});
      expect(popup.transition, desktopStyle ? isNull : isNotNull);
      final context = tester.element(find.byType(ElContextMenu));
      final style = components.menuStyleBuilder(context);
      expect(style.submenuIcon, components.icons.forward);
      final selection = ElSelectionBehavior().buildContextMenu(context, [
        ContextMenuButtonItem(type: .copy, onPressed: () {}),
      ], isAbove: false);
      expect(selection, windows ? isNotNull : isNull);
      final point = tester.getCenter(find.byType(ElContextMenu));
      Future<void> checkMenuAndDismiss() async {
        await tester.pumpAndSettle();
        expect(tester.widget<ElMenu>(find.byType(ElMenu)).style.itemStyle?.minHeight, desktopStyle ? 23 : 48);
        await tester.tapAt(Offset(5, 5));
        await tester.pumpAndSettle();
        expect(find.byType(ElMenu), findsNothing);
      }

      await tester.longPressAt(point, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(find.byType(ElMenu), findsNothing);
      await tester.tapAt(point, kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
      await checkMenuAndDismiss();
      for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.stylus]) {
        await tester.longPressAt(point, kind: kind);
        await checkMenuAndDismiss();
      }

      expect((await buildMenu({})).triggers, isEmpty);
      await tester.tapAt(point, kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
      await tester.longPressAt(point);
      await tester.pumpAndSettle();
      expect(find.byType(ElMenu), findsNothing);
    }, variant: TargetPlatformVariant.only(platform));
  }
}
