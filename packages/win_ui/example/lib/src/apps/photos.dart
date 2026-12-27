import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

import '../desktop/menu.dart';
import '../desktop/session.dart';
import '../desktop/wallpaper.dart';
import '../explorer/app.dart';
import '../files/store.dart';

part 'photo_gallery.dart';
part 'photo_viewer.dart';

/// 多窗口照片应用。选区、放大和平移归窗口；收藏、相机访问记录和磁盘归桌面。
class const PhotosApp({super.key, required final AppInstance instance, required final DesktopSession session})
    extends StatefulWidget {
  static WindowContent open(DesktopSession session, AppInstance instance) => WindowContent(
    title: _title(instance.file),
    titleBar: const WinTitleBarStyle.modern(),
    child: PhotosApp(instance: instance, session: session),
  );

  static String _title(Entry? entry) => entry == null ? '照片' : '照片 - ${entry.name}';

  @override
  State<PhotosApp> createState() => _Photos();
}

enum _Section {
  collection('集锦'),
  favorites('收藏夹'),
  folders('文件夹');

  const _Section(this.label);
  final String label;
}

class _Photos extends State<PhotosApp> {
  DesktopSession get s => widget.session;
  FileStore get fs => s.files;
  AppInstance get instance => widget.instance;
  WinWindow get window => instance.window;
  bool get alive => mounted && !window.closed;
  Color get ink => s.prefs.foreground;
  Color get muted => ink.withValues(alpha: .69);
  Color get surface => s.prefs.surface;
  Color get chrome => Color(s.prefs.dark ? 0xff252525 : 0xfff4f4f4);
  final focus = FocusNode(debugLabel: '照片');
  final query = ValueNotifier('');
  final search = FocusNode(debugLabel: '搜索照片');
  final scroll = ScrollController();
  GlobalKey<WinZoomViewState> viewport = GlobalKey();
  Entry? get file => instance.file;
  _Section section = .collection;
  Entry? folder, deleted;
  bool searching = false, details = false, busy = false;
  bool presentation = false, paused = false;
  int rotation = 0;
  double zoom = 1;
  Timer? _timer;
  List<Entry> pictures = const [], sequence = const [];

  @override
  void initState() {
    super.initState();
    _scan();
    if (file != null) sequence = _siblings(file!);
    fs.addListener(_changed);
    s.favoritePictures.addListener(_refresh);
    s.prefs.addListener(_checkVisibility);
    window.manager.addListener(_activation);
    s.screen.addListener(_activation);
    s.panel.addListener(_activation);
  }

  @override
  void dispose() {
    _timer?.cancel();
    fs.removeListener(_changed);
    s.favoritePictures.removeListener(_refresh);
    s.prefs.removeListener(_checkVisibility);
    window.manager.removeListener(_activation);
    s.screen.removeListener(_activation);
    s.panel.removeListener(_activation);
    focus.dispose();
    search.dispose();
    query.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _refresh() => update(() {});
  void update(VoidCallback action) {
    if (alive) setState(action);
  }

  bool _hidden = false;
  void _checkVisibility() {
    if (_hidden != s.prefs.showHidden) _changed();
  }

  /// 列表来自当前已装载的虚拟磁盘，不读外部图片。按修改时间排序，稳定身份作为次序。
  void _scan() {
    _hidden = s.prefs.showHidden;
    pictures = fs.search(fs.computer, '', showHidden: s.prefs.showHidden).where((e) => e.kind == .image).toList()
      ..sort((a, b) {
        final latest = b.modified.compareTo(a.modified);
        return latest == 0 ? b.id.compareTo(a.id) : latest;
      });
    if (folder != null && !fs.available(folder!)) folder = null;
    if (deleted?.parent != fs.recycle) deleted = null;
  }

  List<Entry> _siblings(Entry e) => [
    for (final item in e.parent?.children ?? const <Entry>[])
      if (item.kind == .image && (item == e || !item.hidden || s.prefs.showHidden)) item,
  ];

  /// 外部删除当前图像时沿原队列前进；没有候选才退回图库。重命名不丢失缩放比例。
  void _changed() {
    if (!alive) return;
    _scan();
    final old = file;
    if (old != null && !fs.available(old)) {
      final index = sequence.indexOf(old);
      final candidates = sequence.where((item) => fs.available(item)).toList();
      _show(
        candidates.isEmpty ? null : candidates[index.clamp(0, candidates.length - 1)],
        list: candidates,
        visit: false,
      );
      return;
    }
    window.title = PhotosApp._title(old);
    _refresh();
  }

  bool _star(Entry e) => s.favoritePictures.value.contains(e.id);

  void _favorite(Entry e) {
    final ids = {...s.favoritePictures.value};
    if (!ids.remove(e.id)) ids.add(e.id);
    s.favoritePictures.value = Set.unmodifiable(ids);
  }

  void _show(Entry? next, {List<Entry>? list, bool visit = true}) {
    if (!alive || (next != null && !fs.available(next))) return;
    update(() {
      instance.file = next;
      if (list != null) sequence = list;
      viewport = GlobalKey();
      zoom = 1;
      rotation = 0;
      if (next == null) {
        details = false;
        presentation = false;
        sequence = const [];
      }
    });
    window.title = PhotosApp._title(next);
    if (visit && next != null) fs.visit(next);
    _activation();
    if (window.active) focus.requestFocus();
  }

  List<Entry> get available => sequence.where((e) => fs.available(e)).toList();

  void _advance(int step) {
    final items = available;
    if (items.length < 2) return;
    _show(items[(items.indexOf(file!) + step) % items.length], visit: !presentation);
  }

  void _turn() {
    update(() {
      rotation = (rotation + 1) % 4;
      zoom = 1;
      viewport = GlobalKey();
    });
    focus.requestFocus();
  }

  /// 放映只在前台计时。锁屏、最小化、点击别的窗口和打开桌面浮层均暂停倒计时。
  void _activation() {
    final playing =
        alive &&
        presentation &&
        !paused &&
        window.active &&
        s.screen.value == .desktop &&
        s.panel.value == .none &&
        available.length > 1;
    if (!playing) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer(const Duration(seconds: 4), () {
        _timer = null;
        if (!alive || !presentation) return;
        _advance(1);
      });
    }
  }

  void _present(bool start) {
    if (file == null && start) {
      final items = _items();
      if (items.isEmpty) return;
      _show(items.first, list: items);
    }
    update(() {
      presentation = start;
      paused = false;
      details = false;
      zoom = 1;
      viewport = GlobalKey();
    });
    _activation();
    focus.requestFocus();
  }

  void _pause() {
    update(() => paused = !paused);
    _activation();
    focus.requestFocus();
  }

  void _toggleInfo() => update(() => details = !details);

  void _use(Entry item, {bool lock = false}) {
    if (!fs.available(item)) return;
    s.prefs.usePicture(item, locked: lock);
    s.notice(lock ? '已设置锁屏界面' : '已设置桌面背景', item.name, source: .photos);
  }

  void _reveal(Entry item) {
    if (fs.available(item)) s.launch(.explorer, file: item, newWindow: true);
  }

  Future<void> _open() async {
    if (busy) return;
    busy = true;
    try {
      final item = await VirtualFileDialog.open(context, filter: .pictures, start: file?.parent ?? fs.pictures);
      if (!mounted || window.closed || item == null || !fs.available(item)) return;
      if (item.kind != .image) {
        await WinDialog.alert(context, title: '照片', message: '请选择图像文件。');
        return;
      }
      _show(item, list: _siblings(item));
    } finally {
      busy = false;
    }
  }

  bool _removable(Entry item) => !item.readOnly && !item.protected && fs.available(item);

  Future<void> _delete(Entry item) async {
    if (busy || !_removable(item)) return;
    busy = true;
    try {
      final ok = await WinDialog.confirm(
        context,
        title: '删除照片',
        message: '要将“${item.name}”移到回收站吗？',
        accept: '删除',
        destructive: true,
      );
      if (!ok || !alive || !_removable(item)) return;
      s.attempt(() {
        fs.recycleItems([item]);
        update(() => deleted = item);
      });
    } finally {
      busy = false;
    }
  }

  /// 不调用全局撤销：别的窗口在删除后也可能刚刚移动了文件。
  void _restore() {
    final item = deleted;
    if (item == null || item.parent != fs.recycle) return;
    s.attempt(() {
      fs.restore([item]);
      _show(item, list: _siblings(item));
    });
  }

  void _back() {
    if (presentation) {
      _present(false);
    } else if (details) {
      _toggleInfo();
    } else if (file != null) {
      _show(null);
    } else if (searching) {
      _search(false);
    } else if (folder != null) {
      update(() => folder = null);
    }
  }

  KeyEventResult _keys(FocusNode node, KeyEvent event) {
    if (!window.active || busy || event is KeyUpEvent) return .ignored;
    final key = event.logicalKey;
    final keys = HardwareKeyboard.instance;
    if (key == .escape || key == .goBack) {
      _back();
    } else if (search.hasFocus) {
      return .ignored;
    } else if (key == .f5 && !presentation && event is KeyDownEvent) {
      _present(true);
    } else if (keys.isControlPressed && key == .keyO && !presentation) {
      _open();
    } else if (keys.isControlPressed && key == .keyF && file == null) {
      _search(true);
    } else if (key == .keyZ && keys.isControlPressed && deleted != null && !presentation) {
      _restore();
    } else if (file == null || keys.isAltPressed) {
      return .ignored;
    } else if (key == .arrowLeft) {
      _advance(-1);
    } else if (key == .arrowRight) {
      _advance(1);
    } else if (presentation) {
      if (key != .space) return .ignored;
      if (event is KeyDownEvent) _pause();
    } else if (key == .delete) {
      _delete(file!);
    } else if (key == .keyR && keys.isControlPressed) {
      _turn();
    } else if (key == .keyI && event is KeyDownEvent) {
      _toggleInfo();
    } else if (key == .digit0 && keys.isControlPressed) {
      viewport.currentState?.reset();
    } else if (key == .equal || key == .numpadAdd) {
      viewport.currentState?.zoomTo(zoom * 1.25);
    } else if (key == .minus || key == .numpadSubtract) {
      viewport.currentState?.zoomTo(zoom / 1.25);
    } else if (Shortcut.copy.matches(event)) {
      fs.copy([file!]);
    } else {
      return .ignored;
    }
    return .handled;
  }

  Widget _tool(
    String name,
    String label,
    WinSymbol symbol,
    VoidCallback? action, {
    bool selected = false,
    bool white = false,
  }) => WinCommandButton(
    key: ValueKey('photo-$name'),
    tooltip: label,
    width: 42,
    height: 44,
    selected: selected,
    onPressed: action,
    style: white
        ? const Style(
            bgColor: Color(0x76000000),
            onHover: Style(bgColor: Color(0xb8000000)),
          )
        : null,
    child: WinIcon(
      symbol,
      size: 18,
      color: white
          ? const Color(0xffffffff)
          : selected
          ? s.prefs.accent
          : ink,
    ),
  );

  @override
  Widget build(BuildContext context) {
    DesktopSession.of(context);
    return WinFluent(
      child: Focus(
        focusNode: focus,
        autofocus: true,
        onKeyEvent: _keys,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: ink, fontSize: 14, height: 1.35),
          child: ColoredBox(
            color: surface,
            child: LayoutBuilder(
              builder: (context, box) => Column(
                children: [
                  if (deleted != null && !presentation)
                    ColoredBox(
                      color: chrome,
                      child: SizedBox(
                        height: 42,
                        child: Row(
                          children: [
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text('已移至回收站：${deleted!.name}', maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                            WinHyperlink('撤销', key: const ValueKey('photo-undo'), onPressed: _restore),
                            _tool('dismiss', '关闭消息', .close, () => update(() => deleted = null)),
                          ],
                        ),
                      ),
                    ),
                  Expanded(child: file == null ? _gallery(box.maxWidth) : _viewer(file!, box.maxWidth)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
