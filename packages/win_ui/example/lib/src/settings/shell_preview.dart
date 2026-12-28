part of 'pages.dart';

/// 只渲染桌面的静态内容，共用停靠、开始分栏和磁贴排版，不注册全局热键或启动第二个时钟。
class const _ShellPreview({
  required final DesktopPreferences prefs,
  required final DateTime now,
  required final bool showMenu,
}) extends StatelessWidget {
  static const _size = Size(1280, 720);
  Color get _shell => prefs.shellTint ?? Color(prefs.useDarkShell ? 0xff242424 : 0xfff3f3f3);

  Widget _menu(StartLayout start) {
    final apps = start.apps;
    final full = prefs.fullStart;
    return Div(
      key: const ValueKey('preview-menu'),
      style: .new(bgColor: _shell.withValues(alpha: prefs.transparency ? (full ? .68 : .94) : 1)),
      child: Div(
        style: .new(color: prefs.shellInk, fontSize: 14, maxLines: 1, textOverflow: .ellipsis),
        child: Row(
          crossAxisAlignment: .stretch,
          children: [
            SizedBox(
              width: StartLayout.rail,
              child: Column(
                children: [
                  for (final symbol in <WinSymbol>[.menu, if (start.single) .list, .search])
                    SizedBox(
                      height: 48,
                      child: Center(child: WinIcon(symbol, size: 16, color: prefs.shellInk)),
                    ),
                  const Spacer(),
                  for (final symbol in <WinSymbol>[.settings, .power])
                    SizedBox(
                      height: 48,
                      child: Center(child: WinIcon(symbol, size: 16, color: prefs.shellInk)),
                    ),
                ],
              ),
            ),
            if (start.list)
              SizedBox(
                width: StartLayout.listWidth,
                child: Div(
                  style: .new(clipBehavior: .hardEdge),
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minHeight: 0,
                    maxHeight: double.infinity,
                    child: Column(
                      mainAxisSize: .min,
                      crossAxisAlignment: .start,
                      children: [
                        for (final (index, app) in apps.indexed) ...[
                          if (index == 0 || app.group != apps[index - 1].group)
                            SizedBox(
                              height: 32,
                              child: Div(
                                style: .new(alignment: .centerLeft, width: '100%'),
                                child: Text(app.group),
                              ),
                            ),
                          SizedBox(
                            height: 36,
                            child: Row(
                              spacing: 10,
                              children: [
                                app.icon(24),
                                Expanded(child: Text(app.title)),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            if (!start.single || !start.list)
              Expanded(
                child: Div(
                  style: .new(clipBehavior: .hardEdge),
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: 0,
                    maxHeight: double.infinity,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(9, full ? 60 : 4, full ? StartLayout.rail + 10 : 10, 0),
                      child: Wrap(
                        alignment: full ? .center : .start,
                        spacing: StartLayout.groupGap,
                        runSpacing: 9,
                        children: [
                          for (final group in prefs.start.groups)
                            SizedBox(
                              width: StartLayout.groupWidth,
                              child: Column(
                                crossAxisAlignment: .start,
                                mainAxisSize: .min,
                                children: [
                                  SizedBox(
                                    height: 38,
                                    child: Div(
                                      style: .new(alignment: .centerLeft, width: '100%'),
                                      child: Text(group.name),
                                    ),
                                  ),
                                  WinTileGrid(
                                    columns: start.tileColumns,
                                    items: [
                                      for (final app in group.items)
                                        WinTileItem(
                                          size: prefs.start.sizeOf(app),
                                          child: Div(
                                            key: ValueKey('preview-tile-${app.name}'),
                                            style: .new(bgColor: start.tileTint),
                                            child: Center(
                                              child: FittedBox(fit: BoxFit.scaleDown, child: app.icon(38)),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dock = DockLayout(_size, prefs);
    final start = StartLayout(dock.panels.size, prefs);
    final inset = dock.panels;
    final menu = start.size();
    final side = dock.edge;
    final bounds = Rect.fromLTWH(
      side == .right ? inset.right - menu.width : inset.left,
      side == .bottom ? inset.bottom - menu.height : inset.top,
      menu.width,
      menu.height,
    );
    return Div(
      style: .new(pointerEvents: .none),
      child: ExcludeSemantics(
        child: ExcludeFocus(
          child: FittedBox(
            child: SizedBox.fromSize(
              size: _size,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  if (showMenu) Positioned.fromRect(rect: bounds, child: _menu(start)),
                  Positioned.fromRect(
                    rect: dock.autoHide && !showMenu ? dock.bar.shift(dock.hidden) : dock.bar,
                    child: WinTaskbar(
                      key: const ValueKey('preview-taskbar'),
                      edge: side,
                      lanes: dock.lanes,
                      compact: dock.compact,
                      dark: prefs.useDarkShell,
                      color: _shell,
                      leading: Flex(
                        direction: side.axis,
                        mainAxisSize: .min,
                        children: [
                          for (final symbol in <WinSymbol>[
                            .windows,
                            if (prefs.searchButton != .hidden) .search,
                            if (prefs.showTaskView) .taskView,
                          ])
                            SizedBox(
                              width: 48,
                              height: prefs.barHeight,
                              child: Center(child: WinIcon(symbol, size: 18)),
                            ),
                        ],
                      ),
                      tasks: [
                        for (final app in prefs.pinnedTasks)
                          SizedBox(width: 48, child: Center(child: app.icon(dock.compact ? 16 : 24))),
                      ],
                      trailing: prefs.showClock
                          ? Padding(
                              padding: const EdgeInsets.all(8),
                              child: Center(
                                widthFactor: 1,
                                heightFactor: 1,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(ShellClock.time(now, hour24: prefs.hour24)),
                                ),
                              ),
                            )
                          : null,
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
