part of 'index.dart';

class _Taskbar extends StatelessWidget {
  const _Taskbar({
    required this.menuSwitch,
    required this.windows,
    required this.onOpen,
    required this.onSelect,
    required this.showClock,
  });

  final bool showClock;

  final Widget menuSwitch;
  final WinWindowController windows;
  final ValueChanged<_Entry> onOpen;
  final ValueChanged<_Entry> onSelect;

  static const _pinned = [
    _Entry.edge,
    _Entry.browser,
    _Entry.folder,
    _Entry.terminal,
    _Entry.git,
    _Entry.code,
    _Entry.studio,
    _Entry.flutter,
  ];

  Widget _button(
    String label,
    Widget? icon, {
    VoidCallback? onTap,
    bool running = false,
    bool active = false,
    double width = 48,
  }) => Semantics(
    label: label,
    button: true,
    child: ElView(
      style: ElStyle(
        width: width,
        height: Win10Layout.taskbarHeight,
        alignment: .center,
        bgColor: active ? const Color(0x32ffffff) : null,
        border: running
            ? const ElBorder.only(borderBottom: ElBorderSide(borderWidth: 2, borderColor: Color(0xff76b9ed)))
            : null,
        onHover: const ElStyle(bgColor: Color(0x37ffffff)),
      ),
      event: onTap == null ? null : ElEvent(onTap: (_) => onTap()),
      child: icon,
    ),
  );

  Widget _picker({required bool search}) => ElPopup(
    placement: .topStart,
    triggers: const {.click},
    dismissOn: const {.outsidePress, .escape},
    viewportPadding: EdgeInsets.zero,
    builder: (context) => _AppPicker(
      search: search,
      entries: search ? _Entry.values : windows.windows.map((w) => w.id).whereType<_Entry>().toList(),
      onOpen: (app) {
        ElPopup.of(context).close();
        onOpen(app);
      },
    ),
    child: search
        ? _button('搜索', _glyph('M2 22l7-7M15 2a7 7 0 1 0 0 14 7 7 0 1 0 0-14Z', 24))
        : _button('任务视图', _glyph('M2 2v20M2 6h15v12H2M17 3v3m0 12v3m4-14v10', 18)),
  );

  Widget get _start => ElPopup(
    placement: .topStart,
    triggers: const {.click},
    dismissOn: const {.outsidePress, .escape},
    viewportPadding: EdgeInsets.zero,
    builder: (context) => _StartMenu(
      windows: windows,
      onOpen: (entry) {
        ElPopup.of(context).close();
        onOpen(entry);
      },
    ),
    child: _button(
      '开始',
      const ElIcon.svg(
        '<svg viewBox="0 0 20 20"><path fill="white" d="M1 4L8 3V9H1ZM9 3L19 1V9H9ZM1 10H8V17L1 16ZM9 10H19V19L9 17Z"/></svg>',
        size: 16,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ElView(
    style: const ElStyle(
      bgColor: Color(0xff101010),
      fontFamily: 'Segoe UI',
      fontFamilyFallback: ['Microsoft YaHei UI', 'Microsoft YaHei'],
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final tasks = {..._pinned, ...windows.windows.map((window) => window.id).whereType<_Entry>()};
        final active = windows.active?.id;
        return Row(
          children: [
            _start,
            if (width >= 920) ...[_picker(search: true), _picker(search: false)],
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final slot = (constraints.maxWidth / tasks.length).clamp(32.0, 50.0);
                  return ElScroll(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final entry in tasks)
                        _button(
                          entry.title,
                          entry.icon(24),
                          width: slot,
                          running: windows[entry] != null,
                          active: entry == active,
                          onTap: () => onSelect(entry),
                        ),
                    ],
                  );
                },
              ),
            ),
            if (width >= 160) menuSwitch,
            if (width >= 640)
              Row(
                spacing: 12,
                children: [
                  _glyph('M4 15l8-8 8 8'),
                  if (width >= 920) _glyph('M3 7h17v12H3zM7 7V3m5 4V3M20 10h2v6h-2M5 12h9'),
                  _glyph('M3 20a17 17 0 0 1 17-17M8 20A12 12 0 0 1 20 8m-7 12a7 7 0 0 1 7-7m-2 7a2 2 0 0 1 2-2'),
                  _glyph('M2 9h4l6-5v16l-6-5H2zM15 8q4 4 0 8M18 5q7 7 0 14'),
                  const ElText('英  拼', style: TextStyle(fontSize: 14, color: Color(0xffffffff))),
                ],
              ),
            if (showClock && width >= 230) const _Clock(),
            if (width >= 460)
              ElView(
                style: const ElStyle(padding: EdgeInsets.symmetric(horizontal: 14)),
                child: _glyph('M2 3h20v14H11l-5 4v-4H2zM6 8h12M6 12h8'),
              ),
            const ElView(
              style: ElStyle(width: 1, height: Win10Layout.taskbarHeight, bgColor: Color(0x44ffffff)),
            ),
            _button('显示桌面', null, width: 6, onTap: windows.toggleDesktop),
          ],
        );
      },
    ),
  );
}

class _AppPicker extends StatefulWidget {
  const _AppPicker({required this.search, required this.entries, required this.onOpen});
  final bool search;
  final List<_Entry> entries;
  final ValueChanged<_Entry> onOpen;

  @override
  State<_AppPicker> createState() => _AppPickerState();
}

class _AppPickerState extends State<_AppPicker> {
  final _query = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.text.trim().toLowerCase();
    final matches = widget.entries.where((app) => app.title.toLowerCase().contains(query)).toList();
    final exact = matches.indexWhere((app) => app.title.toLowerCase() == query);
    if (exact > 0) matches.insert(0, matches.removeAt(exact));
    return ElView(
      autofocus: !widget.search,
      style: ElStyle(
        width: 300,
        height: math.min(380.0, 52.0 + 40 * math.max(1, matches.length)),
        bgColor: const Color(0xff202020),
        color: const Color(0xffffffff),
        fontSize: 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ElScroll(
              children: [
                if (matches.isEmpty)
                  ElView(
                    style: const ElStyle(padding: EdgeInsets.all(12)),
                    child: widget.search ? '未找到应用' : '没有打开的窗口',
                  ),
                for (final entry in matches)
                  ElView(
                    event: ElEvent(onTap: (_) => widget.onOpen(entry)),
                    style: const ElStyle(
                      height: 40,
                      alignment: .centerLeft,
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      onHover: ElStyle(bgColor: Color(0x22ffffff)),
                    ),
                    child: Row(
                      spacing: 12,
                      children: [
                        entry.icon(24),
                        Expanded(child: ElText(entry.title, maxLines: 1, overflow: .ellipsis)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          ElView(
            style: const ElStyle(
              height: 52,
              padding: EdgeInsets.symmetric(horizontal: 14),
              alignment: .centerLeft,
              bgColor: Color(0xff353535),
            ),
            child: widget.search
                ? Row(
                    spacing: 10,
                    children: [
                      const ElText('搜索'),
                      Expanded(
                        child: EditableText(
                          controller: _query,
                          focusNode: _focus,
                          autofocus: true,
                          cursorColor: const Color(0xffffffff),
                          backgroundCursorColor: const Color(0xff888888),
                          style: const TextStyle(fontSize: 14, color: Color(0xffffffff)),
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) {
                            if (matches.isNotEmpty) widget.onOpen(matches.first);
                          },
                        ),
                      ),
                    ],
                  )
                : const ElText('任务视图'),
          ),
        ],
      ),
    );
  }
}

class _Clock extends StatefulWidget {
  const _Clock();

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  DateTime _now = DateTime.now();
  Timer? _timer;

  void _schedule() {
    final next = DateTime(_now.year, _now.month, _now.day, _now.hour, _now.minute + 1);
    _timer = Timer(next.difference(_now), () {
      setState(() => _now = DateTime.now());
      _schedule();
    });
  }

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ElView(
    style: const ElStyle(
      width: 84,
      alignment: .center,
      textAlign: .center,
      fontSize: 12,
      lineHeight: 1.3,
      color: Color(0xffffffff),
    ),
    child: '${_now.hour}:${_now.minute.toString().padLeft(2, '0')}\n${_now.year}/${_now.month}/${_now.day}',
  );
}
