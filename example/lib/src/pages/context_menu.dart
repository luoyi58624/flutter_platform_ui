import 'package:core_widgets/base_widgets.dart' show ContextMenu;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import '../commons/shortcuts/index.dart';
import 'example_page.dart';

/// 同一份文件命令，桌面右键打开紧凑菜单，移动端长按打开触屏菜单。
class ContextMenuPage extends StatelessWidget {
  const ContextMenuPage({super.key, required this.shortcuts});

  /// 菜单与应用级快捷键共用导航命令和可用状态。
  final AppShortcuts shortcuts;

  static const _apps = [
    MenuItem(title: '预览（默认）', leading: _AppIcon(Color(0xff79b1ed), '览')),
    MenuItem(
      title: 'Sketch',
      leading: _AppIcon(
        Color(0xfff4b13e),
        Icon.svg(
          '<svg viewBox="0 0 16 16"><path d="M8 5.5 10.5 8 8 10.5 5.5 8Z" fill="none" stroke="#fff9d3"/></svg>',
          size: 16,
        ),
      ),
    ),
    MenuItem(
      title: 'Visual Studio Code',
      leading: _AppIcon(
        Color(0xff3c86b9),
        Icon.svg(
          '<svg viewBox="0 0 16 16"><path d="M6.5 4 4.5 8 6.5 12 M9.5 4 11.5 8 9.5 12" '
          'fill="none" stroke="#fff" stroke-width="1.5"/></svg>',
          size: 16,
        ),
      ),
    ),
    MenuItem.divider(),
    MenuItem(
      title: '更多应用',
      children: [
        MenuItem(
          title: '设计工具',
          children: [
            MenuItem(title: 'Figma', leading: _AppIcon(Color(0xff8655d8), 'F')),
            MenuItem(title: 'Adobe XD', leading: _AppIcon(Color(0xffa52a83), 'Xd')),
          ],
        ),
        MenuItem(
          title: '浏览器',
          children: [
            MenuItem(title: 'Safari', leading: _AppIcon(Color(0xff3285df), 'S')),
            MenuItem(title: 'Chrome', leading: _AppIcon(Color(0xff329766), 'C')),
            MenuItem(title: 'Firefox', leading: _AppIcon(Color(0xffed7425), 'F')),
          ],
        ),
      ],
    ),
    MenuItem(title: '其他…'),
  ];

  static const _items = [
    MenuItem.divider(),
    MenuItem(title: '移到废纸篓', shortcut: Shortcut(LogicalKeyboardKey.backspace, primary: true)),
    MenuItem.divider(),
    MenuItem(title: '显示简介', shortcut: Shortcut(LogicalKeyboardKey.keyI, primary: true)),
    MenuItem(title: '重新命名'),
    MenuItem(title: '压缩“设计稿”'),
    MenuItem(title: '制作替身', shortcut: Shortcut(LogicalKeyboardKey.keyA, control: true, meta: true)),
    MenuItem(title: '快速查看', shortcut: Shortcut(LogicalKeyboardKey.space)),
    MenuItem.divider(),
    MenuItem(title: '拷贝', shortcut: Shortcut.copy),
    MenuItem(title: '共享…'),
    MenuItem.divider(),
    MenuItem(
      title: Div(
        style: Style(height: 22, alignment: Alignment.centerLeft, fontSize: 12, color: Color(0xff92929a)),
        child: '标签',
      ),
      disabled: true,
    ),
    MenuItem(title: _Tags(), disabled: true),
  ];

  @override
  Widget build(BuildContext context) {
    final history = shortcuts.history;
    final desktop = defaultTargetPlatform.isDesktop;
    return ExamplePage(
      title: '右键菜单',
      child: ListenableBuilder(
        listenable: history,
        builder: (_, child) => ContextMenu(
          menus: [
            MenuItem(
              title: '后退',
              shortcut: AppShortcuts.backKey,
              disabled: !history.canGoBack,
              onPressed: history.goBack,
            ),
            MenuItem(
              title: '前进',
              shortcut: AppShortcuts.forwardKey,
              disabled: !history.canGoForward,
              onPressed: history.goForward,
            ),
            MenuItem(title: '打开测试页面', shortcut: AppShortcuts.openTestKey, onPressed: shortcuts.openTestPage),
            const MenuItem.divider(),
            const MenuItem(title: '打开', shortcut: Shortcut(LogicalKeyboardKey.keyO, primary: true)),
            MenuItem(
              title: '打开方式',
              submenuStyle: desktop
                  ? const MenuStyle(style: Style(width: 180, fontSize: 12), leadingPolicy: .none)
                  : null,
              children: _apps,
            ),
            ..._items,
          ],
          style: PlatformMenuStyle.resolve(
            desktop ? const MenuStyle(style: Style(width: 248, fontFamily: 'Segoe UI')) : null,
          ),
          itemStyleBuilder: PlatformMenuStyle.itemStyle,
          backIcon: ComponentProvider.of(context).icons?.back,
          viewportPadding: const EdgeInsets.all(12),
          child: child!,
        ),
        child: const Div(
          style: Style(
            bgColor: Color(0xffedeef1),
            alignment: Alignment.bottomCenter,
            padding: EdgeInsets.only(bottom: 36),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Icon.svg(
                '<svg viewBox="0 0 32 32" fill="none" stroke="currentColor" stroke-width="1.6">'
                '<rect x="6" y="2" width="20" height="28" rx="10"/>'
                '<path d="M16 2v11H6"/><path d="M16 2a10 10 0 0 1 10 10v1H16Z" fill="currentColor"/></svg>',
                color: Color(0xff758196),
                size: 18,
              ),
              Flexible(
                child: Div(
                  style: Style(fontSize: 13, color: Color(0xff596579)),
                  child: '在此处右键单击或长按',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppIcon extends StatelessWidget {
  const _AppIcon(this.color, this.child);

  final Color color;
  final Object child;

  @override
  Widget build(BuildContext context) => Div(
    style: Style(
      width: 16,
      height: 16,
      alignment: Alignment.center,
      borderRadius: BorderRadius.circular(4),
      bgColor: color,
      color: const Color(0xffffffff),
      fontSize: 9,
      fontWeight: .w600,
    ),
    child: child,
  );
}

class _Tags extends StatelessWidget {
  const _Tags();

  @override
  Widget build(BuildContext context) {
    return Div(
      style: const Style(height: 28, padding: EdgeInsets.only(left: 1, bottom: 4), alignment: Alignment.centerLeft),
      child: Row(
        spacing: 11,
        children: [
          for (final color in const [
            0xfff47269,
            0xffeeaa59,
            0xffeac65b,
            0xff77bd7b,
            0xff6ca9e9,
            0xffb28bd5,
            0xffaaaab0,
          ])
            Div(
              style: Style(width: 13, height: 13, borderRadius: BorderRadius.circular(7), bgColor: Color(color)),
            ),
        ],
      ),
    );
  }
}
