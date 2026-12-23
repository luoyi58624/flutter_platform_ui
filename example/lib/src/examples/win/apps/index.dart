part of '../index.dart';

/// 应用实例、桌面偏好和文稿仅在当前桌面会话内共享。
class _Programs {
  final windows = WinWindowController();
  final preferences = ValueNotifier((wallpaper: true, icons: true, clock: true));
  final drafts = <_Entry, String>{};

  void dispose() {
    windows.dispose();
    preferences.dispose();
  }

  void open(_Entry entry) {
    if (windows[entry] case final window?) {
      window.activate();
      return;
    }
    final size = switch (entry) {
      _Entry.calculator => const Size(320, 448),
      _Entry.calendar => const Size(392, 410),
      _Entry.settings || _Entry.display => const Size(460, 420),
      _Entry.flutter || _Entry.store => const Size(820, 540),
      _Entry.browser || _Entry.edge || _Entry.github => const Size(700, 440),
      _ => const Size(660, 420),
    };
    windows.open(
      id: entry,
      title: entry.title,
      icon: entry.icon(16),
      size: size,
      child: ElView(
        key: ValueKey('app-${entry.name}'),
        style: const ElStyle(
          width: '100%',
          height: '100%',
          fontSize: 13,
          fontFamily: 'Segoe UI',
          fontFamilyFallback: ['Microsoft YaHei UI', 'Microsoft YaHei'],
          clipBehavior: Clip.hardEdge,
        ),
        child: _build(entry),
      ),
    );
  }

  // 新增入口必须指定内容，避免桌面、任务栏、搜索和磁贴各自维护一份启动逻辑。
  Widget _build(_Entry entry) => switch (entry) {
    _Entry.computer ||
    _Entry.folder ||
    _Entry.network ||
    _Entry.recycle ||
    _Entry.user ||
    _Entry.docs ||
    _Entry.downloads ||
    _Entry.pictures ||
    _Entry.music ||
    _Entry.videos => _Explorer(apps: this, initial: entry),
    _Entry.store => _Store(this),
    _Entry.manager => _TaskManager(windows),
    _Entry.settings || _Entry.display => _Settings(this),
    _Entry.flutter => const _Gallery(),
    _Entry.edge || _Entry.browser || _Entry.github => _LibraryPage(entry, this),
    _Entry.terminal || _Entry.git || _Entry.mobaxterm => _Console(entry, this),
    _Entry.document ||
    _Entry.notepad ||
    _Entry.code ||
    _Entry.webstorm ||
    _Entry.studio ||
    _Entry.word ||
    _Entry.mail => _Editor(entry, this),
    _Entry.excel => const _Sheet(),
    _Entry.powerpoint => const _Slides(),
    _Entry.wallpaper || _Entry.photos || _Entry.camera => _Photo(entry),
    _Entry.calculator => const _Calculator(),
    _Entry.calendar => const _Calendar(),
    _Entry.xbox || _Entry.defender => _Activity(entry, this),
  };
}

const _blue = Color(0xff0067b8);
const _ink = Color(0xff202020);
const _muted = Color(0xff626262);
const _paper = Color(0xfff3f3f3);

Widget _label(String text, {double size = 13, Color color = _ink, bool bold = false, int lines = 1}) => ElView(
  style: ElStyle(
    fontSize: size,
    color: color,
    fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
    maxLines: lines,
    textOverflow: .ellipsis,
  ),
  child: text,
);

Widget _action(String title, VoidCallback run, {bool active = false, Key? key}) => ElView(
  key: key,
  event: ElEvent(onTap: (_) => run()),
  style: ElStyle(
    height: 32,
    alignment: .center,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    bgColor: active ? _blue : const Color(0xffe8e8e8),
    onHover: ElStyle(bgColor: active ? const Color(0xff005799) : const Color(0xffd6eaff)),
    onFocusVisible: const ElStyle(border: ElBorder.all(borderColor: _blue)),
  ),
  child: _label(title, color: active ? const Color(0xffffffff) : _ink),
);

/// 工具栏保持单行，窄窗口横向滚动，正文独立滚动。
Widget _workspace(List<Widget> tools, Widget body) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    ElView(
      style: const ElStyle(height: 44, bgColor: _paper),
      child: ElScroll(scrollDirection: Axis.horizontal, padding: const EdgeInsets.all(6), spacing: 4, children: tools),
    ),
    Expanded(child: body),
  ],
);

Widget _appRow(_Entry entry, VoidCallback open, {String? subtitle, Widget? trailing, Key? key}) => ElView(
  key: key,
  event: ElEvent(onTap: (_) => open()),
  style: const ElStyle(
    width: '100%',
    height: 54,
    alignment: .centerLeft,
    padding: EdgeInsets.symmetric(horizontal: 14),
    onHover: ElStyle(bgColor: Color(0xffe5f3ff)),
    onFocusVisible: ElStyle(bgColor: Color(0xffcce8ff)),
  ),
  child: Row(
    spacing: 12,
    children: [
      entry.icon(30),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label(entry.title),
            if (subtitle != null) _label(subtitle, size: 11, color: _muted),
          ],
        ),
      ),
      ?trailing,
    ],
  ),
);

Widget _heading(String title, {String? detail}) => ElView(
  style: const ElStyle(padding: EdgeInsets.fromLTRB(16, 14, 12, 8)),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      _label(title, size: 19, bold: true),
      if (detail != null) _label(detail, size: 12, color: _muted, lines: 3),
    ],
  ),
);
