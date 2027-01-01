import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../desktop/catalog.dart';
import '../desktop/device.dart';
import '../desktop/session.dart';
import '../desktop/wallpaper.dart';
import '../files/store.dart';
import '../settings/catalog.dart';
import 'browser.dart';

part 'edge_pages.dart';
part 'guides.dart';

/// Windows 风格的本地浏览器。浏览的是示例内的帮助、设置索引和虚拟文档，不发出网络请求。
class const EdgeApp({super.key, required final LocalBrowser browser}) extends StatefulWidget {
  static WindowContent open(DesktopSession session, AppInstance instance) {
    final model = LocalBrowser(session, instance);
    final key = GlobalKey<_Edge>();
    return WindowContent(
      title: model.title,
      titleBar: const WinTitleBarStyle(height: 38, showTitle: false, showIcon: false, background: _TabSurface()),
      caption: Focus(
        canRequestFocus: false,
        onKeyEvent: (n, e) => key.currentState?._keys(n, e) ?? .ignored,
        child: _TabRow(model: model),
      ),
      child: EdgeApp(key: key, browser: model),
      onClosed: model.dispose,
    );
  }

  @override
  State<EdgeApp> createState() => _Edge();
}

class _TabSurface extends StatelessWidget {
  const _TabSurface();
  @override
  Widget build(BuildContext context) =>
      Div(style: .new(bgColor: .new(DesktopSession.of(context).prefs.dark ? 0xff202020 : 0xffdee1e6)));
}

class const _TabRow({required final LocalBrowser model}) extends StatelessWidget {
  Widget _icon(String path) {
    if (model.entry(path) case final file?) return ShellIcon.entry(file);
    if (model.guide(path) case final app?) return app.icon(16);
    if (model.setting(path) case final page?) return WinIcon(page.icon);
    return switch (path) {
      LocalBrowser.history => const WinIcon(.recent),
      LocalBrowser.favorites => const WinIcon(.favorite),
      LocalBrowser.permissions => const WinIcon(.shield),
      _ => DeskApp.edge.icon(16),
    };
  }

  @override
  Widget build(BuildContext context) {
    final prefs = DesktopSession.of(context).prefs;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.28,
      child: Div(
        style: .new(alignment: .bottomLeft, widthFactor: 1),
        child: ListenableBuilder(
          listenable: model,
          builder: (context, _) => WinDocumentTabs<BrowserTab>(
            value: model.current,
            onAdd: model.add,
            onChanged: (next) => model.select(next!),
            onClose: model.close,
            onReorder: model.reorder,
            tabs: [
              for (final tab in model.tabs)
                TabItem(
                  value: tab,
                  semanticLabel: model.label(tab.route),
                  label: Row(
                    key: ValueKey('edge-tab-${tab.id}'),
                    children: [
                      _icon(tab.route),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          model.label(tab.route),
                          style: .new(fontSize: 13, color: prefs.foreground, maxLines: 1, textOverflow: .ellipsis),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Edge extends State<EdgeApp> {
  LocalBrowser get model => widget.browser;
  DesktopSession get s => model.session;
  String get route => model.route;
  Color get ink => s.prefs.foreground;
  Color get edge => ink.withValues(alpha: s.prefs.highContrast ? .78 : .16);
  Color get muted => ink.withValues(alpha: .7);
  Color get paper => s.prefs.surface;
  Color get panel => Color(s.prefs.dark ? 0xff292929 : 0xffffffff);
  Color get chrome => Color(s.prefs.dark ? 0xff393939 : 0xfff2f4f7);
  Color get link => Color(s.prefs.dark ? 0xff8ed4ff : 0xff005a9e);
  final focus = FocusNode(debugLabel: '本地浏览器');
  final addressFocus = FocusNode(debugLabel: '地址栏');
  final addressKey = GlobalKey<InputState>();
  late final ValueNotifier<String> address;
  late (BrowserTab, String, int) state;
  final _site = <DeviceAccess, bool>{};
  bool get alive => mounted && !model.instance.window.closed;

  @override
  void initState() {
    super.initState();
    state = (model.current, route, model.revision);
    address = ValueNotifier(model.display(route));
    model.addListener(_change);
    s.device.addListener(_checkPermissions);
  }

  @override
  void dispose() {
    model.removeListener(_change);
    s.device.removeListener(_checkPermissions);
    address.dispose();
    addressFocus.dispose();
    focus.dispose();
    super.dispose();
  }

  void _change() {
    if (!alive) return;
    model.instance.window.title = model.title;
    final next = (model.current, route, model.revision);
    final changed = state != next;
    if (changed) _site.clear();
    state = next;
    if (changed || !addressFocus.hasFocus) address.value = model.display(route);
    if (changed) {
      // 输入框提交回调之后还会执行失焦。等页面替换完毕再接管快捷键，
      // 否则连续两次 Ctrl+L、Ctrl+T 等命令可能发给客户区外的窗框。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!alive || state != next || !model.instance.window.active || s.panel.value != .none) return;
        if (route == LocalBrowser.home) {
          _focusAddress();
        } else {
          focus.requestFocus();
        }
      });
    }
    setState(() {});
  }

  void _checkPermissions() => _site.removeWhere((permission, _) => !s.device.accepts(permission, .edge));

  void _access(DeviceAccess permission) {
    final stop = _site[permission] == true;
    if (stop || s.device.requestSample(permission, .edge)) setState(() => _site[permission] = !stop);
  }

  void _focusAddress() {
    addressFocus.requestFocus();
    addressKey.currentState?.selectAll();
  }

  void _submit(String text) {
    model.navigate(text);
    address.value = model.display(route);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (alive && model.instance.window.active && !focus.hasFocus && s.panel.value == .none) focus.requestFocus();
    });
  }

  KeyEventResult _keys(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent || !alive || !model.instance.window.active) return .ignored;
    final key = e.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    final shift = keyboard.isShiftPressed;
    if (key == .escape && addressFocus.hasFocus) {
      address.value = model.display(route);
      focus.requestFocus();
    } else if (key == .f5) {
      model.reload();
    } else if (key == .browserBack || const Shortcut(.arrowLeft, alt: true).matches(e)) {
      model.step(-1);
    } else if (key == .browserForward || const Shortcut(.arrowRight, alt: true).matches(e)) {
      model.step(1);
    } else if (keyboard.isControlPressed && !keyboard.isAltPressed) {
      if (key == .keyL) {
        _focusAddress();
      } else if (key == .keyT) {
        shift ? model.reopen() : model.add();
      } else if (key == .keyW) {
        model.close(model.current);
      } else if (key == .keyR) {
        model.reload();
      } else if (key == .keyD) {
        model.bookmark();
      } else if (key == .keyH) {
        model.go(LocalBrowser.history);
      } else if (key == .keyO && shift) {
        model.go(LocalBrowser.favorites);
      } else if (key == .tab || key == .pageDown || key == .pageUp) {
        final steps = shift || key == .pageUp ? -1 : 1;
        model.select(model.tabs[(model.tabs.indexOf(model.current) + steps) % model.tabs.length]);
      } else if (key == .equal || key == .numpadAdd) {
        model.zoom(.1);
      } else if (key == .minus || key == .numpadSubtract) {
        model.zoom(-.1);
      } else if (key == .digit0) {
        model.zoom(0);
      } else {
        return .ignored;
      }
    } else {
      return .ignored;
    }
    return .handled;
  }

  List<MenuItem> _menu() => [
    MenuItem(title: '新建标签页', shortcut: const Shortcut(.keyT, primary: true), onPressed: model.add),
    MenuItem(
      title: '重新打开关闭的标签页',
      shortcut: const Shortcut(.keyT, primary: true, shift: true),
      disabled: !model.canReopen,
      onPressed: model.reopen,
    ),
    const MenuItem.divider(),
    MenuItem(
      title: '收藏夹',
      shortcut: const Shortcut(.keyO, primary: true, shift: true),
      onPressed: () => model.go(LocalBrowser.favorites),
    ),
    MenuItem(
      title: '历史记录',
      shortcut: const Shortcut(.keyH, primary: true),
      onPressed: () => model.go(LocalBrowser.history),
    ),
    MenuItem(title: '站点权限', onPressed: () => model.go(LocalBrowser.permissions)),
    const MenuItem.divider(),
    MenuItem(
      title: '缩放  ${(model.current.zoom * 100).round()}%',
      children: [
        MenuItem(title: '放大', onPressed: () => model.zoom(.1), disabled: model.current.zoom >= 2),
        MenuItem(title: '缩小', onPressed: () => model.zoom(-.1), disabled: model.current.zoom <= .5),
        MenuItem(title: '还原', onPressed: () => model.zoom(0), shortcut: const Shortcut(.digit0, primary: true)),
      ],
    ),
    MenuItem(title: '帮助和反馈', onPressed: () => model.go(model.app(.edge))),
    MenuItem(
      title: '关闭标签页',
      shortcut: const Shortcut(.keyW, primary: true),
      onPressed: () => model.close(model.current),
    ),
  ];

  Widget _tool(String key, String label, WinSymbol glyph, VoidCallback? onPressed, {bool selected = false}) =>
      WinCommandButton(
        key: ValueKey('edge-$key'),
        width: 36,
        height: 34,
        selected: selected,
        tooltip: label,
        style: const Style(borderRadius: BorderRadius.all(Radius.circular(4))),
        onPressed: onPressed,
        child: WinIcon(glyph, size: 17, color: selected ? s.prefs.accent : ink),
      );

  Widget _chrome(double width) => Div(
    style: .new(bgColor: panel),
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            const SizedBox(width: 4),
            _tool('back', '后退 (Alt+左键)', .back, model.current.canBack ? () => model.step(-1) : null),
            if (width >= 445)
              _tool('forward', '前进 (Alt+右键)', .forward, model.current.canForward ? () => model.step(1) : null),
            if (width >= 350) _tool('reload', '刷新 (F5)', .refresh, model.reload),
            if (width >= 550) _tool('home', '主页', .home, () => model.go(LocalBrowser.home)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: WinFluent(
                  enabled: false,
                  child: Input(
                    key: addressKey,
                    modelValue: address,
                    focusNode: addressFocus,
                    placeholder: '搜索此桌面或输入本地地址',
                    style: Style(bgColor: chrome, borderRadius: BorderRadius.circular(17), fontSize: 14, height: 34),
                    themeData: WinInputThemeData(
                      prefix: WinIcon(
                        route == LocalBrowser.home
                            ? .search
                            : model.entry(route) != null
                            ? .document
                            : .info,
                        size: 15,
                        color: ink,
                      ),
                    ),
                    maxLength: 2048,
                    onSubmitted: _submit,
                  ),
                ),
              ),
            ),
            if (model.current.zoom != 1 && width >= 650)
              WinCommandButton(
                height: 30,
                tooltip: '重置缩放',
                onPressed: () => model.zoom(0),
                child: '${(model.current.zoom * 100).round()}%',
              ),
            _tool(
              'star',
              model.bookmarked ? '从收藏夹中删除' : '添加到收藏夹 (Ctrl+D)',
              .favorite,
              model.bookmark,
              selected: model.bookmarked,
            ),
            if (width >= 618) _tool('history', '历史记录 (Ctrl+H)', .recent, () => model.go(LocalBrowser.history)),
            if (width >= 710) _tool('permission', '站点权限', .shield, () => model.go(LocalBrowser.permissions)),
            WinMenuButton(
              key: const ValueKey('edge-menu'),
              width: 36,
              height: 34,
              tooltip: '设置及其他',
              getItems: _menu,
              child: const WinIcon(.more, size: 18),
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    DesktopSession.of(context);
    return WinFluent(
      child: Focus(
        autofocus: true,
        focusNode: focus,
        onKeyEvent: _keys,
        child: Div(
          style: .new(color: ink, fontSize: 15, lineHeight: 1.45),
          child: Div(
            style: .new(bgColor: paper),
            child: LayoutBuilder(
              builder: (context, box) => Column(
                children: [
                  _chrome(box.maxWidth),
                  Div(
                    style: .new(bgColor: edge),
                    child: const SizedBox(width: double.infinity, height: 1),
                  ),
                  Expanded(
                    child: MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        textScaler: TextScaler.linear(
                          (MediaQuery.textScalerOf(context).scale(15) / 15 * model.current.zoom).clamp(.5, 3),
                        ),
                      ),
                      child: KeyedSubtree(
                        key: ValueKey(state),
                        child: Builder(builder: (context) => _page(context, box.maxWidth)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
