part of 'index.dart';

/// 左侧快捷栏、应用索引和磁贴共用同一个弹层，列表和磁贴各自滚动。
class _StartMenu extends StatefulWidget {
  const _StartMenu({required this.windows, required this.onOpen});

  final WinWindowController windows;
  final ValueChanged<_Entry> onOpen;

  @override
  State<_StartMenu> createState() => _StartMenuState();
}

class _StartMenuState extends State<_StartMenu> {
  static const _apps = <String, List<_Entry>>{
    '最近添加': [.flutter, .webstorm],
    'E': [.flutter, .excel],
    'G': [.git, .github, .browser],
    'J': [.calculator, .notepad],
    'K': [.display],
    'M': [.edge, .store, .mobaxterm],
    'P': [.powerpoint],
    'R': [.calendar, .manager],
    'S': [.settings],
    'V': [.studio, .code],
    'W': [.webstorm, .defender, .word, .folder],
    'X': [.xbox, .camera],
    'Y': [.mail],
    'Z': [.photos, .terminal],
  };
  static const _left = <String, List<_Entry>>{
    '开发': [.studio, .code, .webstorm, .flutter, .browser, .github, .git, .mobaxterm],
    '常用工具': [.manager, .settings, .defender, .network, .computer, .folder, .recycle, .xbox],
    '办公': [.word, .excel, .powerpoint, .calendar],
  };
  static const _right = <String, List<_Entry>>{
    'Microsoft': [.store, .notepad, .edge, .mail, .calculator, .terminal, .display],
    '我的': [.pictures, .photos, .user, .camera, .downloads, .music, .videos, .docs],
  };

  bool _expanded = false;
  bool _power = false;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final available = math.max(0.0, size.height - Win10Layout.taskbarHeight);
    final height = math.min(available, (available * .735).clamp(360.0, 640.0));
    final columns = size.width >= 1180
        ? 2
        : size.width >= 752
        ? 1
        : 0;
    final width = math.min(size.width, 324.0 + columns * 428);
    return ElView(
      key: const ValueKey('win-start'),
      autofocus: true,
      style: ElStyle(
        width: width,
        height: height,
        bgColor: const Color(0xff202020),
        color: const Color(0xffffffff),
        fontFamily: 'Segoe UI',
        fontFamilyFallback: const ['Microsoft YaHei UI', 'Microsoft YaHei'],
        fontSize: 12,
        userSelect: .none,
        clipBehavior: .hardEdge,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            left: 56,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _list()),
                if (columns > 0) _tiles(columns == 2 ? _left : {..._left, ..._right}),
                if (columns == 2) _tiles(_right),
              ],
            ),
          ),
          if (_power || _expanded)
            Positioned.fill(
              child: ElView(
                style: const ElStyle(bgColor: Color(0x00000000)),
                event: ElEvent(
                  onTap: (_) => setState(() {
                    _expanded = false;
                    _power = false;
                  }),
                ),
              ),
            ),
          Positioned(left: 0, top: 0, bottom: 0, child: _rail(height)),
          if (_power)
            Positioned(
              left: 0,
              bottom: 48,
              child: ElView(
                style: const ElStyle(
                  width: 224,
                  bgColor: Color(0xff343434),
                  padding: EdgeInsets.symmetric(vertical: 4),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _row('显示桌面', _glyph('M3 4h18v13H3zM12 17v4M7 21h10'), () {
                      ElPopup.of(context).close();
                      widget.windows.toggleDesktop();
                    }),
                    _row('关闭所有窗口', _glyph('M5 5l14 14M5 19L19 5'), () {
                      ElPopup.of(context).close();
                      for (final window in widget.windows.windows.toList()) {
                        window.close();
                      }
                    }),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _rail(double height) {
    final shortcuts = <_Entry, String>{
      .user: 'M4 22a8 8 0 0 1 16 0M12 2a5 5 0 1 0 0 10 5 5 0 1 0 0-10Z',
      .downloads: 'M12 2v14m-6-6 6 6 6-6M4 21h16',
      .docs: 'M5 2h9l5 5v15H5zM14 2v6h5M8 13h8M8 17h8',
      .folder: 'M2 5h8l2 2h10v13H2zM2 10h20',
      .settings: 'M9 4l1-2h4l1 2 3 1 2 0 2 4-2 2v2l2 2-2 4-3-1-2 2-1 2h-4l-1-2-2-2-3 1-2-4 2-2v-2L2 9l2-4h3zM12 8a4 4 0 1 0 0 8 4 4 0 1 0 0-8Z',
    };
    Widget button(String label, String path, VoidCallback action) => _row(label, _glyph(path), action, rail: true);
    final items = shortcuts.entries.skip((7 - (height / 48).floor()).clamp(0, 5));
    return ElView(
      style: ElStyle(
        width: _expanded ? 248 : 48,
        bgColor: _expanded ? const Color(0xff2b2b2b) : const Color(0xff202020),
      ),
      child: Column(
        children: [
          if (height >= 96)
            button(
              '开始菜单',
              'M1 6h22M1 12h22M1 18h22',
              () => setState(() {
                _expanded = !_expanded;
                _power = false;
              }),
            ),
          const Spacer(),
          for (final item in items) button(item.key.title, item.value, () => widget.onOpen(item.key)),
          if (height >= 48) button('电源', 'M12 1v11M7 4a9 9 0 1 0 10 0', () => setState(() => _power = !_power)),
        ],
      ),
    );
  }

  Widget _row(String label, Widget icon, VoidCallback action, {bool rail = false}) => Semantics(
    label: label,
    button: true,
    excludeSemantics: true,
    onTap: action,
    child: ElView(
      event: ElEvent(onTap: (_) => action()),
      style: ElStyle(
        height: rail ? 48 : 36,
        width: '100%',
        alignment: .centerLeft,
        onHover: const ElStyle(bgColor: Color(0x22ffffff)),
        onFocusVisible: const ElStyle(bgColor: Color(0x33ffffff)),
      ),
      child: Row(
        children: [
          ElView(
            style: ElStyle(width: rail ? 48 : 40, alignment: .center),
            child: icon,
          ),
          if (!rail || _expanded) Expanded(child: ElText(label, maxLines: 1, overflow: .ellipsis)),
        ],
      ),
    ),
  );

  Widget _list() => ElScroll(
    key: const ValueKey('start-apps'),
    padding: const EdgeInsets.only(top: 10, right: 12, bottom: 12),
    children: [
      for (final group in _apps.entries) ...[
        ElView(
          style: const ElStyle(height: 32, alignment: .centerLeft, padding: EdgeInsets.only(left: 10)),
          child: group.key,
        ),
        for (final entry in group.value) _row(entry.title, entry.icon(24), () => widget.onOpen(entry)),
      ],
    ],
  );

  Widget _tiles(Map<String, List<_Entry>> groups) => ElView(
    style: const ElStyle(width: 428, height: '100%'),
    child: ElScroll(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        for (final group in groups.entries) ...[
          ElView(
            style: const ElStyle(height: 49, fontSize: 13, alignment: .centerLeft, padding: EdgeInsets.only(top: 8)),
            child: group.key,
          ),
          for (int i = 0; i < group.value.length; i += 4)
            ElView(
              style: const ElStyle(height: 104, alignment: .topLeft),
              child: Row(spacing: 4, children: [for (final app in group.value.skip(i).take(4)) _tile(app)]),
            ),
        ],
      ],
    ),
  );

  Widget _tile(_Entry app) {
    void open() => widget.onOpen(app);
    return Semantics(
      label: app.title,
      button: true,
      excludeSemantics: true,
      onTap: open,
      child: ElView(
        key: ValueKey('start-tile-${app.name}'),
        event: ElEvent(onTap: (_) => open()),
        style: const ElStyle(
          width: 100,
          height: 100,
          bgColor: Color(0xff353535),
          onHover: ElStyle(
            bgColor: Color(0xff464646),
            border: ElBorder.all(borderWidth: 2, borderColor: Color(0x88ffffff)),
          ),
          onFocusVisible: ElStyle(border: ElBorder.all(borderWidth: 2, borderColor: Color(0xffffffff))),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ElView(
              style: const ElStyle(alignment: .center),
              child: app.icon(32),
            ),
            Positioned(left: 8, right: 6, bottom: 5, child: ElText(app.title, maxLines: 2, overflow: .ellipsis)),
          ],
        ),
      ),
    );
  }
}
