import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import 'app_drag.dart';
import 'catalog.dart';
import 'clock.dart';
import 'pins.dart';
import 'portrait.dart';
import 'preferences.dart';
import 'session.dart';
import 'shell_button.dart';
import 'start_layout.dart';
import 'wallpaper.dart';

part 'tiles.dart';
part 'start_frame.dart';

/// Windows 10 开始菜单。按键搜索、字母跳转、磁贴和快捷栏指向同一份应用目录。
class StartMenu extends StatefulWidget {
  const StartMenu({super.key, required this.area});
  final Size area;
  @override
  State<StartMenu> createState() => _StartMenuState();
}

class _StartMenuState extends State<StartMenu> {
  late DesktopSession session;
  DesktopPreferences get prefs => session.prefs;
  late List<DeskApp> _apps;
  final _groups = <String, GlobalKey>{};
  final _appKeys = <DeskApp, GlobalKey>{};
  final _power = GlobalKey<PopupState>(), _account = GlobalKey<PopupState>();
  final _scroll = GlobalKey<ScrollState>();
  final _focus = FocusNode(debugLabel: '开始菜单');
  Timer? _hover;
  bool _expanded = false, _letters = false;
  bool? _listOnly;
  int _index = -1;

  @override
  void dispose() {
    _hover?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _reveal(GlobalKey? key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || key?.currentContext == null) return;
      Scroll.reveal(
        key!.currentContext!,
        alignment: 0,
        duration: prefs.animations ? const Duration(milliseconds: 110) : Duration.zero,
      );
    });
  }

  KeyEventResult _keys(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape && (_expanded || _letters)) {
      setState(() {
        _expanded = false;
        _letters = false;
      });
      return .handled;
    }
    if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowUp) {
      final step = key == LogicalKeyboardKey.arrowUp ? -1 : 1;
      // 刚点击过侧栏时，不能让下一次回车再次触发“所有应用”按钮。
      _focus.requestFocus();
      setState(() {
        _letters = false;
        _index = _index < 0 ? (step > 0 ? 0 : _apps.length - 1) : (_index + step) % _apps.length;
        _listOnly = true;
      });
      _reveal(_appKeys.putIfAbsent(_apps[_index], GlobalKey.new));
      return .handled;
    }
    if (key == LogicalKeyboardKey.enter && _index >= 0) {
      session.launch(_apps[_index]);
      return .handled;
    }
    final text = event.character;
    final keyboard = HardwareKeyboard.instance;
    if (text != null &&
        text.trim().isNotEmpty &&
        text.runes.first >= 32 &&
        !keyboard.isControlPressed &&
        !keyboard.isAltPressed &&
        !keyboard.isMetaPressed) {
      if (_letters && _groups.containsKey(text.toUpperCase())) {
        setState(() => _letters = false);
        _reveal(_groups[text.toUpperCase()]);
      } else {
        session.show(.search, query: text);
      }
      return .handled;
    }
    return .ignored;
  }

  List<MenuItem> _actions(DeskApp app, {bool tile = false}) {
    final pinned = prefs.pinnedStart.contains(app);
    final task = prefs.pinnedTasks.contains(app);
    final size = prefs.start.sizeOf(app);
    return [
      MenuItem(
        title: pinned ? '从“开始”屏幕取消固定' : '固定到“开始”屏幕',
        leading: WinIcon(pinned ? .unpin : .pin),
        onPressed: () => prefs.pinTile(app, !pinned),
      ),
      if (tile)
        MenuItem(
          title: '调整大小',
          children: [
            for (final (value, label) in const [
              (WinTileSize.small, '小'),
              (WinTileSize.medium, '中'),
              (WinTileSize.wide, '宽'),
              (WinTileSize.large, '大'),
            ])
              MenuItem(
                title: label,
                selected: value == size,
                onPressed: () => prefs.update((p) => p.start.resize(app, value)),
              ),
          ],
        ),
      if (tile)
        MenuItem(
          title: '移动到',
          children: [
            for (final (index, group) in prefs.start.groups.indexed)
              MenuItem(
                title: group.name.isEmpty ? '未命名组 ${index + 1}' : group.name,
                selected: group.items.contains(app),
                disabled: group.items.contains(app),
                onPressed: () => prefs.update((p) => p.start.move(app, to: group)),
              ),
            MenuItem(
              title: '新建组',
              leading: const WinIcon(.add),
              onPressed: () => prefs.update((p) => p.start.move(app)),
            ),
          ],
        ),
      MenuItem(
        title: '更多',
        children: [
          if (tile && (app == .photos || app == .calendar))
            MenuItem(
              title: prefs.start.live(app) ? '关闭动态磁贴' : '打开动态磁贴',
              onPressed: () => prefs.update((p) => p.start.toggleLive(app)),
            ),
          MenuItem(
            title: task ? '从任务栏取消固定' : '固定到任务栏',
            leading: WinIcon(task ? .unpin : .pin),
            onPressed: () => prefs.pinTask(app, !task),
          ),
          if (app.multiple)
            MenuItem(
              title: '打开新窗口',
              leading: const WinIcon(.add),
              onPressed: () => session.launch(app, newWindow: true),
            ),
          MenuItem(
            title: '应用设置',
            leading: const WinIcon(.settings),
            onPressed: () => session.launch(.settings, page: 'apps'),
          ),
        ],
      ),
    ];
  }

  Widget _app(DeskApp app, {bool duplicate = false}) => WinContextMenu(
    key: duplicate ? ValueKey('recent-${app.name}') : _appKeys.putIfAbsent(app, GlobalKey.new),
    getItems: () => _actions(app),
    child: AppDrag(
      app: app,
      child: ShellButton(
        key: ValueKey('${duplicate ? 'frequent' : 'app'}-${app.name}'),
        height: 36,
        onPressed: () => session.launch(app),
        selected: !duplicate && _index >= 0 && _apps[_index] == app,
        child: Row(
          children: [
            const SizedBox(width: 10),
            app.icon(24),
            const SizedBox(width: 10),
            Expanded(
              child: Text(app.title, style: .new(maxLines: 1, textOverflow: .ellipsis)),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _indexView() {
    final letters = ['&', '#', ...List.generate(26, (i) => String.fromCharCode(65 + i))];
    return Scroll(
      children: [
        VirtualPadding(
          padding: const .symmetric(horizontal: 5, vertical: 16),
          child: VirtualGrid(
            crossAxisCount: 5,
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
            aspectRatio: 1,
            children: [
              for (final letter in letters)
                if (_groups.containsKey(letter))
                  ShellButton(
                    label: letter,
                    onPressed: () {
                      setState(() => _letters = false);
                      _reveal(_groups[letter]);
                    },
                    child: Center(child: Text(letter, style: .new(fontSize: 19))),
                  )
                else
                  Center(
                    child: Text(letter, style: .new(fontSize: 19, color: prefs.shellInk.withValues(alpha: .32))),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _appList() {
    final sorted = session.launches.entries.where((e) => e.key.shownInStart && prefs.installed(e.key)).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final groups = <String, List<DeskApp>>{};
    for (final app in _apps) {
      (groups[app.group] ??= []).add(app);
    }
    final sections = <List<Widget>>[
      if (prefs.showFrequent && sorted.isNotEmpty)
        [
          const Padding(padding: EdgeInsets.fromLTRB(10, 6, 0, 9), child: Text('最常用')),
          for (final entry in sorted.take(3)) _app(entry.key, duplicate: true),
        ],
      for (final group in groups.entries)
        [
          ShellButton(
            key: _groups.putIfAbsent(group.key, GlobalKey.new),
            height: 32,
            onPressed: () => setState(() => _letters = true),
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Div(
                style: .new(alignment: .centerLeft, width: '100%'),
                child: Text(group.key),
              ),
            ),
          ),
          for (final app in group.value) _app(app),
        ],
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final full = prefs.fullStart;
        final count = full ? (box.maxWidth / 270).floor().clamp(1, _apps.length < 14 ? 3 : 4) : 1;
        final width = full ? math.min(248.0, box.maxWidth - 5) : box.maxWidth - 5;
        // 按完整字母段分列，不拆开标题和对应应用；方向键的前进顺序仍然是先上后下。
        final columns = <List<Widget>>[[]];
        var left = sections.fold(0, (n, group) => n + group.length);
        for (final group in sections) {
          final slots = count - columns.length + 1;
          final current = columns.last;
          if (slots > 1 && current.isNotEmpty && current.length + group.length / 2 > (left + current.length) / slots) {
            columns.add([]);
          }
          columns.last.addAll(group);
          left -= group.length;
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            Offstage(
              offstage: _letters,
              child: Scroll(
                key: _scroll,

                children: [
                  Padding(
                    padding: .fromLTRB(0, full && box.maxHeight > 460 ? 60 : 8, 5, 14),
                    child: Row(
                      mainAxisAlignment: .center,
                      crossAxisAlignment: .start,
                      spacing: 22,
                      children: [
                        for (final column in columns)
                          SizedBox(
                            width: width,
                            child: Column(crossAxisAlignment: .stretch, children: column),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_letters)
              Div(
                style: .new(alignment: full ? .center : .topCenter, width: '100%', height: '100%'),
                child: Div(style: .new(maxWidth: 356, maxHeight: 465), child: _indexView()),
              ),
          ],
        );
      },
    );
  }

  Widget _railButton(WinSymbol symbol, String label, VoidCallback action, {String? key, Widget? icon}) => ShellButton(
    key: key == null ? null : ValueKey('start-$key'),
    label: label,
    height: 48,
    onPressed: action,
    child: LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          SizedBox.square(dimension: 48, child: Center(child: icon ?? WinIcon(symbol, size: 16))),
          if (box.maxWidth >= 110)
            Expanded(
              child: Text(label, style: .new(fontWeight: symbol == .menu ? FontWeight.w600 : null)),
            ),
        ],
      ),
    ),
  );

  void _screen(SessionScreen state) {
    session.dismiss();
    session.screen.value = state;
  }

  Widget _rail(bool single, bool list) {
    final fill = prefs.shellTint ?? Color(prefs.useDarkShell ? 0xff242424 : 0xfff3f3f3);
    final user = WinPopupMenu(
      popupKey: _account,
      triggers: const {},
      placement: .topStart,
      items: [
        MenuItem(
          title: '更改帐户设置',
          leading: const WinIcon(.person),
          onPressed: () => session.launch(.settings, page: 'account'),
        ),
        MenuItem(title: '锁定', leading: const WinIcon(.lock), onPressed: () => _screen(.locked)),
      ],
      child: _railButton(
        .person,
        prefs.user,
        () => _account.currentState?.toggle(),
        key: 'user',
        icon: AccountPortrait(picture: prefs.accountPicture, size: 24, shell: true),
      ),
    );
    final power = WinPopupMenu(
      popupKey: _power,
      triggers: const {},
      placement: .topStart,
      items: [
        MenuItem(title: '睡眠', leading: const WinIcon(.moon), onPressed: () => _screen(.asleep)),
        MenuItem(
          title: session.device.phase == .ready ? '更新并关机' : '关机',
          leading: const WinIcon(.power),
          onPressed: () => session.requestPower(context, shutdown: true),
        ),
        MenuItem(
          title: session.device.phase == .ready ? '更新并重启' : '重启',
          leading: const WinIcon(.refresh),
          onPressed: () => session.requestPower(context),
        ),
      ],
      child: _railButton(.power, '电源', () => _power.currentState?.toggle(), key: 'power'),
    );
    return Div(
      event: .new(
        onPointerEnter: (_) {
          _hover?.cancel();
          _hover = Timer(const Duration(milliseconds: 650), () {
            if (mounted) setState(() => _expanded = true);
          });
        },
        onPointerExit: (_) {
          _hover?.cancel();
          if (_expanded) setState(() => _expanded = false);
        },
      ),
      child: Div(
        style: .new(
          width: _expanded ? 252 : 48,
          bgColor: _expanded ? fill : const Color(0x00000000),
          boxShadow: _expanded
              ? const [BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(3, 0))]
              : null,
          transition: [.field(.width, prefs.animations ? const Duration(milliseconds: 110) : Duration.zero)],
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final short = box.maxHeight < 410;
            return Column(
              children: [
                _railButton(.menu, '开始', () {
                  _hover?.cancel();
                  setState(() => _expanded = !_expanded);
                }, key: 'menu'),
                if (single && prefs.pinnedStart.isNotEmpty && box.maxHeight >= 192)
                  _railButton(list ? .tiles : .list, list ? '固定的磁贴' : '所有应用', () {
                    _focus.requestFocus();
                    setState(() {
                      _listOnly = !list;
                      _letters = false;
                      _index = -1;
                      _expanded = false;
                    });
                  }, key: 'switch'),
                if (box.maxHeight >= 320) _railButton(.search, '搜索', () => session.show(.search), key: 'search'),
                const Spacer(),
                if (box.maxHeight >= 250) user,
                if (!short) ...[
                  _railButton(.document, '文档', () => session.openPlace(.documents), key: 'documents'),
                  _railButton(.picture, '图片', () => session.openPlace(.pictures), key: 'pictures'),
                ],
                if (box.maxHeight >= 155)
                  _railButton(.settings, '设置', () => session.launch(.settings), key: 'settings'),
                power,
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    session = DesktopSession.of(context);
    final layout = StartLayout(widget.area, prefs);
    _apps = layout.apps;
    if (_index >= _apps.length) _index = -1;
    final single = layout.single;
    final list = prefs.pinnedStart.isEmpty || (_listOnly ?? layout.list);
    return _StartFrame(
      layout: layout,
      child: Focus(
        autofocus: true,
        focusNode: _focus,
        onKeyEvent: _keys,
        child: WinFlyoutSurface(
          key: const ValueKey('start-panel'),
          color: prefs.shellTint,
          dark: prefs.useDarkShell,
          translucent: prefs.transparency,
          tintOpacity: prefs.fullStart ? .65 : .92,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  left: StartLayout.rail,
                  right: prefs.fullStart && widget.area.width > 750 ? StartLayout.rail : 0,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (single && list) Expanded(child: _appList()),
                    if (!single) SizedBox(width: StartLayout.listWidth, child: _appList()),
                    if (!single || !list)
                      Expanded(
                        child: _Tiles(layout: layout, actions: (app) => _actions(app, tile: true)),
                      ),
                  ],
                ),
              ),
              Positioned(top: 0, bottom: 0, left: 0, child: _rail(single, list)),
            ],
          ),
        ),
      ),
    );
  }
}
