import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _Components extends Components {
  const _Components(this.icons);

  @override
  final PlatformIcons? icons;
}

void main() {
  testWidgets('桌面预设转发到 Fluent 图标集', (tester) async {
    const icons = PlatformIcons.desktop();
    expect(const Components().icons, same(icons));
    expect((icons.back as Icon).name, 'fluent:arrow-left-16-regular');
  }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.macOS, TargetPlatform.linux}));

  testWidgets('移动预设转发到 Ionicons 图标集', (tester) async {
    const icons = PlatformIcons.mobile();
    expect(const Components().icons, same(icons));
    expect((icons.back as Icon).name, 'ion:chevron-back-outline');
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

  test('基础控件的图标可离线使用，方向性箭头会随 RTL 镜像', () {
    for (final icons in const [PlatformIcons.desktop(), PlatformIcons.mobile()]) {
      for (final icon in [
        icons.submenu,
        icons.more,
        icons.check,
        icons.remove,
        icons.treeExpand,
        icons.tableExpand,
        icons.sortAscending,
        icons.sortDescending,
      ]) {
        expect((icon as Icon).svgSource, contains('currentColor'));
      }
      expect((icons.treeExpand as Icon).matchTextDirection, isTrue);
      expect((icons.tableExpand as Icon).matchTextDirection, isTrue);
    }
  });

  testWidgets('同一菜单和工具条跟随图标预设，切换图标集不依赖设备平台', (tester) async {
    const desktop = PlatformIcons.desktop();
    const mobile = PlatformIcons.mobile();
    const child = Column(
      mainAxisSize: .min,
      children: [
        Menu(
          style: MenuStyle.defaultMobileStyle,
          items: [
            MenuItem(
              title: '打开方式',
              children: [MenuItem(title: '预览')],
            ),
          ],
        ),
        SizedBox(
          width: 72,
          child: FloatingToolbar(
            items: [
              MenuItem(title: '复制'),
              MenuItem(title: '粘贴'),
            ],
          ),
        ),
      ],
    );
    for (final icons in [desktop, mobile]) {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Overlay.wrap(
            child: Center(
              child: ComponentProvider(components: _Components(icons), child: child),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byWidget(icons.submenu as Icon)), const Size.square(14));
      expect(tester.getSize(find.byWidget(icons.more as Icon)), const Size.square(18));
    }
  });

  testWidgets('菜单项后缀优先于样式图标，样式图标优先于平台预设', (tester) async {
    const preset = PlatformIcons.mobile();
    const custom = SizedBox.square(key: ValueKey('custom'), dimension: 12);
    const trailing = SizedBox.square(key: ValueKey('trailing'), dimension: 15);
    const children = [MenuItem(title: '预览')];
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Overlay.wrap(
          child: const Center(
            child: ComponentProvider(
              components: _Components(preset),
              child: Menu(
                style: MenuStyle(submenuIcon: custom),
                items: [
                  MenuItem(title: '打开方式', children: children),
                  MenuItem(title: '更多', trailing: trailing, children: children),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byWidget(trailing), findsOneWidget);
    expect(find.byWidget(custom), findsOneWidget);
    expect(find.byWidget(preset.submenu as Icon), findsNothing);
  });
}
