import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart' show WinSymbol, WinTaskbarEdge;

import '../files/store.dart';
import 'catalog.dart';
import 'pins.dart';

enum Wallpaper {
  windows('Windows', Color(0xff0078d4)),
  solid('纯色', Color(0xff0067b8)),
  dusk('暮色山谷', Color(0xff8764b8)),
  ocean('海岸线', Color(0xff038387)),
  aurora('极光之夜', Color(0xff008272)),
  fjord('峡湾晨曦', Color(0xff0063b1)),
  dunes('沙丘', Color(0xffca5010)),
  glacier('流冰', Color(0xff3268a1)),
  silk('绯色丝绸', Color(0xffbf3077)),
  indigo('靛蓝', Color(0xff6b69d6)),
  custom('自定义图片', Color(0xff0078d4));

  const Wallpaper(this.title, this.accent);
  final String title;
  final Color accent;

  static Wallpaper? fromFile(String? target) => switch (target) {
    'assets/desktop.jpg' => windows,
    'wallpaper:dusk' => dusk,
    'wallpaper:ocean' => ocean,
    'wallpaper:aurora' => aurora,
    'wallpaper:fjord' => fjord,
    'wallpaper:dunes' => dunes,
    'wallpaper:glacier' => glacier,
    'wallpaper:silk' => silk,
    'wallpaper:indigo' => indigo,
    _ => null,
  };
}

enum WindowsTheme {
  standard('Windows', .windows),
  light('Windows (浅色)', .windows, shellDark: false),
  dusk('暮色山谷', .dusk, dark: true),
  sea('海岸线', .ocean),
  aero('Windows 7', .windows);

  const WindowsTheme(this.title, this.wallpaper, {this.shellDark = true, this.dark = false});
  final String title;
  final Wallpaper wallpaper;
  final bool shellDark, dark;
  bool get usesAero => this == aero;
  Color get accent => usesAero ? const Color(0xff0066cc) : wallpaper.accent;
}

enum DesktopOrder { manual, name, type, size, date }

enum SearchButton { hidden, icon, box }

enum AccountPicture { silhouette, letters, dusk, ocean }

/// 使用逻辑像素描述模拟显示器；null 跟随宿主窗口，不切换宿主显示模式。
typedef DisplayMode = ({Size? resolution, bool portrait, double scale});

enum FocusPolicy { off, priority, alarms }

/// 操作中心与网络面板共享的操作标识。布局只存标识，不缓存窗口、回调或开关的旧值。
enum QuickAction {
  tablet('平板模式', .tablet, 'tablet'),
  network('网络', .wifi, 'network'),
  bluetooth('蓝牙', .bluetooth, 'bluetooth'),
  settings('所有设置', .settings),
  focus('专注助手', .moon, 'focus'),
  night('夜间模式', .sun, 'night'),
  flight('飞行模式', .airplane, 'flight'),
  display('显示设置', .monitor, 'display'),
  lock('锁定', .lock),
  notifications('通知', .message, 'notifications'),
  tasks('任务管理器', .graph),
  note('便笺', .document),
  battery('节电模式', .battery, 'battery'),
  clipboard('剪贴板', .paste, 'clipboard'),
  nearby('附近共享', .share, 'share'),
  location('位置', .globe, 'location'),
  wifi('WLAN', .wifi, 'wifi'),
  project('投影', .projection, 'project'),
  volume('音量', .volume, 'sound'),
  magnifier('放大镜', .zoomIn, 'magnifier');

  const QuickAction(this.title, this.symbol, [this.settingsPage]);
  final String title;
  final WinSymbol symbol;
  final String? settingsPage;

  static const List<QuickAction> defaults = [
    .tablet,
    .network,
    .bluetooth,
    .settings,
    .focus,
    .night,
    .flight,
    .display,
    .lock,
    .notifications,
    .tasks,
    .note,
  ];
}

/// 个性化和系统设置仅保存在当前会话。用一次 [update] 提交通一组相关选项。
class DesktopPreferences extends ChangeNotifier {
  DesktopPreferences({this.win7 = false, this._dark = false});

  bool win7, _dark;
  bool get dark => highContrast ? contrastDark : _dark;
  set dark(bool value) => _dark = value;
  bool shellDark = true;
  Color _accent = const Color(0xff0078d4);
  bool automaticAccent = false;
  bool customColors = true;
  final List<Color> recentAccents = [const Color(0xff0078d4)];
  Color get accent {
    if (highContrast) return Color(contrastDark ? 0xff1aebff : 0xff003399);
    return automaticAccent ? (wallpaper == .solid ? background : wallpaper.accent) : _accent;
  }

  set accent(Color next) {
    automaticAccent = false;
    _accent = next;
    recentAccents.remove(next);
    recentAccents.insert(0, next);
    if (recentAccents.length > 5) recentAccents.removeLast();
  }

  bool accentOnWindows = false;
  bool accentOnShell = false;
  bool _transparency = true;
  bool get transparency => !highContrast && _transparency;
  set transparency(bool on) => _transparency = on;
  bool animations = true;
  bool highContrast = false;
  bool contrastDark = true;
  bool showWallpaper = true;
  double textScale = 1;
  DisplayMode display = (resolution: null, portrait: false, scale: 1.0);
  double brightness = 100;
  Wallpaper _wallpaper = Wallpaper.windows;
  Wallpaper get wallpaper => _wallpaper;
  set wallpaper(Wallpaper value) {
    _wallpaper = value;
    if (value != .custom) _desktopPng = null;
  }

  Color background = const Color(0xff0067b8);
  BoxFit fit = BoxFit.cover;
  Wallpaper? _lockWallpaper;
  Wallpaper? get lockWallpaper => _lockWallpaper;
  set lockWallpaper(Wallpaper? value) {
    _lockWallpaper = value;
    if (value != .custom) _lockPng = null;
  }

  Uint8List? _desktopPng, _lockPng;
  Uint8List? get desktopPng => _desktopPng;
  Uint8List? get lockPng => _lockPng;

  /// 自定义背景保留不可变图片数据，原虚拟文件被改名或回收后仍可显示。
  void usePicture(Entry image, {bool locked = false}) {
    final kind = image.png == null ? Wallpaper.fromFile(image.target) : Wallpaper.custom;
    if (kind == null || image.kind != .image) return;
    update((_) {
      if (locked) {
        lockWallpaper = kind;
        _lockPng = image.png;
      } else {
        wallpaper = kind;
        _desktopPng = image.png;
        showWallpaper = true;
      }
    });
  }

  bool lockAgenda = true;
  bool showIcons = true;
  bool showComputer = true;
  bool showRecycle = true;
  bool showNetwork = false;
  bool showProfile = false;
  bool autoArrange = false;
  bool alignToGrid = true;
  double iconSize = 32;
  DesktopOrder iconOrder = DesktopOrder.manual;
  bool showExtensions = false;
  bool showHidden = false;
  bool compactTaskbar = false;
  bool lockTaskbar = true;
  WinTaskbarEdge taskbarEdge = .bottom;
  int taskbarRows = 1;
  int taskbarColumns = 1;
  bool autoHideTaskbar = false;
  bool showTaskView = true;
  bool peekDesktop = true;
  bool showClock = true;
  bool showDate = true;
  bool showVolume = true;
  bool showNetworkStatus = true;
  bool showBattery = false;
  SearchButton searchButton = SearchButton.icon;
  bool startFullScreen = false;
  bool moreStartTiles = false;
  int startColumns = 1;
  double startHeight = 624;
  bool get fullStart => startFullScreen || tabletMode;
  bool showAppList = true;
  bool showFrequent = false;
  bool showRecent = true;
  bool openThisPC = false;
  bool singleClick = false;
  bool snapping = true;
  bool snapAssist = true;
  bool showAllDesktopTasks = false;
  bool switchAllDesktopWindows = false;
  bool nightLight = false;
  int nightStrength = 50;
  FocusPolicy focusPolicy = FocusPolicy.off;
  bool get focusAssist => focusPolicy != .off;
  set focusAssist(bool on) => focusPolicy = on ? .alarms : .off;
  final Set<DeskApp> priorityApps = {.calendar};
  bool notifications = true;
  bool actionsExpanded = true;
  List<QuickAction> _actions = QuickAction.defaults;
  List<QuickAction> get quickActions => _actions;

  /// 只有点击“完成”才提交草稿。取消和关闭操作中心都不改变已生效的排列。
  void setQuickActions(Iterable<QuickAction> items) => update((p) => p._actions = List.unmodifiable(items.toSet()));
  bool banners = true;
  bool showMessageCount = true;
  int bannerSeconds = 5;
  bool tabletMode = false;
  bool saver = false;
  bool dimOnSaver = true;
  int screenMinutes = 10;
  int sleepMinutes = 30;
  bool lockAfterSleep = true;
  bool keepSearchHistory = true;
  bool trackUsage = true;
  bool searchAll = true;
  final Set<int> ignoredFolders = {};
  bool wifi = true;
  bool bluetooth = false;
  bool airplane = false;
  bool muted = false;
  double volume = 38;
  String? network = '家庭网络';
  static const networks = ['家庭网络', '工作室', '访客网络', '移动热点', '客厅 - 5G'];
  String user = 'Windows 用户';
  AccountPicture accountPicture = AccountPicture.silhouette;
  bool hour24 = true;
  bool firstDayMonday = true;
  bool seconds = false;
  int? utcOffset;
  bool automaticTime = true;
  Duration _clockAdjustment = Duration.zero;
  String dateSeparator = '/';
  bool englishInput = false;
  bool gameBar = true;
  bool gameMode = false;
  bool largerCursor = false;
  Color caretColor = const Color(0xff0078d4);
  int caretWidth = 1;
  bool narrator = false;
  bool announceFocus = true;
  bool showFocusLabel = true;
  bool magnifier = false;
  int magnification = 150;
  bool imageInBrowser = false;
  bool textInBrowser = false;

  /// 打开方式与默认应用共享同一份可选项。卸载照片后不能再从右键菜单启动它。
  List<DeskApp> handlers(FileKind kind) => switch (kind) {
    .image => [if (installed(.photos)) .photos, .edge],
    .text => const [.notepad, .edge],
    _ => const [],
  };

  DeskApp? defaultHandler(FileKind kind) => switch (kind) {
    .image => imageInBrowser || !installed(.photos) ? .edge : .photos,
    .text => textInBrowser ? .edge : .notepad,
    .archive => .explorer,
    _ => null,
  };

  void associate(FileKind kind, DeskApp app) {
    if (!handlers(kind).contains(app)) return;
    update((p) {
      if (kind == .image) {
        p.imageInBrowser = app == .edge;
      } else {
        p.textInBrowser = app == .edge;
      }
    });
  }

  String get theme =>
      WindowsTheme.values
          .where(
            (t) =>
                t.usesAero == win7 &&
                t.shellDark == shellDark &&
                t.dark == dark &&
                wallpaper == t.wallpaper &&
                accent == t.accent,
          )
          .firstOrNull
          ?.title ??
      '自定义';

  void applyTheme(WindowsTheme theme) => update((p) {
    win7 = theme.usesAero;
    dark = theme.dark;
    shellDark = theme.shellDark;
    customColors = dark != shellDark;
    showWallpaper = true;
    wallpaper = theme.wallpaper;
    accent = theme.accent;
    accentOnShell = false;
    accentOnWindows = false;
    highContrast = false;
  });
  final List<DeskApp> pinnedTasks = [.edge, .explorer, .settings, .tasks];
  final start = StartPins();
  Iterable<DeskApp> get pinnedStart => start.apps;
  final Set<DeskApp> startup = {};
  final Set<DeskApp> disabledNotifications = {};
  final Set<DeskApp> removed = {};

  /// 卸载仅隐藏示例桌面内的可选程序。系统工具和正在编辑的文档不能被移除。
  static const optional = {DeskApp.projects, DeskApp.calculator, DeskApp.photos, DeskApp.calendar};
  bool installed(DeskApp app) => !removed.contains(app);
  void install(DeskApp app, bool active) {
    if (!optional.contains(app) || installed(app) == active) return;
    update((p) {
      if (active) {
        removed.remove(app);
      } else {
        removed.add(app);
        startup.remove(app);
        start.pin(app, false);
        pinnedTasks.remove(app);
      }
    });
  }

  /// 手动校时时只记录虚拟表盘差值，不改应用运行时长、文件日期或宿主系统时间。
  void setClock(DateTime requested, DateTime now) => update((p) {
    _clockAdjustment = requested.difference(_zoneTime(now));
    automaticTime = false;
  });

  void setAutomaticTime(bool enabled) => update((p) {
    automaticTime = enabled;
    if (enabled) _clockAdjustment = Duration.zero;
  });

  /// 模拟时区采用固定 UTC 偏移，未指定时跟随宿主时间。
  DateTime localTime(DateTime time) {
    return _zoneTime(automaticTime ? time : time.add(_clockAdjustment));
  }

  DateTime _zoneTime(DateTime time) {
    if (utcOffset == null) return time;
    final adjusted = time.toUtc().add(Duration(minutes: utcOffset!));
    return DateTime(
      adjusted.year,
      adjusted.month,
      adjusted.day,
      adjusted.hour,
      adjusted.minute,
      adjusted.second,
      adjusted.millisecond,
      adjusted.microsecond,
    );
  }

  Color get foreground => highContrast ? Color(dark ? 0xffffffff : 0xff000000) : Color(dark ? 0xfff5f5f5 : 0xff141414);
  Color get surface => Color(
    dark
        ? highContrast
              ? 0xff000000
              : 0xff202020
        : 0xffffffff,
  );
  Color get shellInk => Color(useDarkShell ? 0xffffffff : 0xff141414);
  Color? get shellTint => highContrast
      ? surface
      : accentOnShell
      ? Color.lerp(accent, const Color(0xff000000), .45)
      : null;
  bool get useDarkShell => highContrast ? contrastDark : shellDark || accentOnShell;
  double get barHeight => compactTaskbar ? 30 : 40;

  /// 横向与侧边任务栏分别记住行列数。小屏只缩小可见行数，不覆盖用户在大屏的设置。
  int get taskbarLanes => taskbarEdge.vertical ? taskbarColumns : taskbarRows;
  set taskbarLanes(int value) {
    if (taskbarEdge.vertical) {
      taskbarColumns = value;
    } else {
      taskbarRows = value;
    }
  }

  void update(void Function(DesktopPreferences current) change) {
    change(this);
    notifyListeners();
  }

  void pinTask(DeskApp app, bool pinned) => update((prefs) {
    if (pinned && !installed(app)) return;
    pinnedTasks.remove(app);
    if (pinned) pinnedTasks.add(app);
  });

  void pinTile(DeskApp app, bool pinned) => update((prefs) {
    if (pinned && !installed(app)) return;
    start.pin(app, pinned);
  });

  void setAirplane(bool on) => update((p) {
    airplane = on;
    if (on) {
      wifi = false;
      bluetooth = false;
      network = null;
    }
  });

  void setWifi(bool on) => update((p) {
    wifi = on;
    if (on) {
      airplane = false;
    } else {
      network = null;
    }
  });

  void setBluetooth(bool on) => update((p) {
    bluetooth = on;
    if (on) airplane = false;
  });

  /// 恢复容易使内容不可见或溢出的显示选项，不重置会话的文件、音量或帐户。
  void restoreDisplay() => update((p) {
    display = (resolution: null, portrait: false, scale: 1.0);
    textScale = 1;
    magnifier = false;
    largerCursor = false;
    narrator = false;
    caretWidth = 1;
    caretColor = const Color(0xff0078d4);
    brightness = 100;
    nightLight = false;
    highContrast = false;
    showWallpaper = true;
    animations = true;
    saver = false;
  });
}
