import 'dart:async';

import 'package:win_example/src/ui.dart';

import '../files/store.dart';
import '../host/machine.dart';
import '../settings/catalog.dart';
import '../tasks/system.dart';
import 'agenda.dart';
import 'catalog.dart';
import 'device.dart';
import 'preferences.dart';

/// 桌面上互斥的浮出面板。窗口内容仍由窗口宿主管理。
enum ShellPanel {
  none,
  start,
  search,
  taskView,
  volume,
  network,
  clock,
  tray,
  notifications,
  language,
  battery,
  game,
  clipboard,
}

/// 菜单打开时不缓存目标。选择记录后重新解析焦点窗口，复用其权限、冲突对话框和选区。
typedef FilePasteTarget = ({Entry folder, Future<void> Function() paste});

enum SessionScreen { desktop, locked, blank, asleep, off }

/// 单个窗口的稳定身份。进程号是会话内的模拟编号，绝不传给宿主进程 API。
class AppInstance {
  AppInstance(this.app, this.pid, this.started, {this.file, this.machine, String? page}) : route = ValueNotifier(page);
  final DeskApp app;
  final int pid;
  final DateTime started;

  /// 创建时固定数据源，切换模式不能把已打开的模拟文件窗口变成本机窗口。
  final MachineSource? machine;

  /// 当前正在浏览或编辑的文件，导航和另存为时更新，避免按过期路径复用窗口。
  Entry? file;
  final ValueNotifier<String?> route;
  late final WinWindow window;
  bool Function()? mayClose;
  FilePasteTarget? Function()? pasteTarget;

  /// 电源操作需要先询问所有草稿；取消时尚未关闭其他窗口。
  Future<bool> Function()? preparePower;
  VoidCallback? _release;

  void _dispose() {
    pasteTarget = null;
    _release?.call();
    _release = null;
    route.dispose();
  }

  @override
  String toString() => '${app.name}:$pid';
}

/// 应用提供客户区和可选标题栏命令，不需要自己再画窗口框架。
class const WindowContent({
  required final Widget child,
  final Widget? caption,
  final WinTitleBarStyle titleBar = const WinTitleBarStyle(),
  final String? title,
  final Widget? icon,

  /// 同一应用的不同窗口可以按内容选择初始尺寸；最小尺寸和工作区约束仍由外壳处理。
  final Size? initialSize,
  final VoidCallback? onClosed,
});

typedef SessionAlert = ({String title, String text, DeskApp? source, DateTime time});

/// 桌面外壳只依赖启动协议。业务页面由应用注册表提供，文件和设置在各窗口间共享。
class DesktopSession {
  DesktopSession({
    required this.buildContent,
    bool win7 = false,
    bool dark = false,
    DateTime Function()? clock,
    this.machine,
    bool useHost = false,
  }) : _useHost = useHost && machine != null,
       prefs = DesktopPreferences(win7: win7, dark: dark),
       files = FileStore(clock: clock),
       now = clock ?? DateTime.now,
       started = (clock ?? DateTime.now)();

  final WindowContent Function(DesktopSession session, AppInstance app) buildContent;
  final DateTime Function() now;

  /// 未注册宿主的桌面（例如 Web）不提供本机入口。
  final MachineSource? machine;
  bool _useHost;
  bool get useHost => _useHost;

  /// 关闭本机模式只销毁本机数据视图，保留模拟桌面的文件、草稿与窗口。
  void toggleHost() {
    if (machine == null) return;
    dismiss();
    _useHost = !_useHost;
    if (_useHost) {
      launch(.explorer, newWindow: true);
    } else {
      for (final instance in instances.where((i) => i.machine != null).toList()) {
        instance.window.close();
      }
    }
  }

  MachineSource? _source(DeskApp app, Entry? file) {
    if (!_useHost) return null;
    if (app == .tasks || app == .explorer && (file == null || file == files.computer)) return machine;
    return null;
  }

  /// 开始菜单和任务栏的系统位置跟随当前模式。已有虚拟窗口传入的 Entry
  /// 仍只交给 openEntry，不允许将同名模拟文件解析成真实文件。
  void openPlace(HostPlace place) {
    if (_useHost) {
      launch(.explorer, page: place.name, newWindow: true);
      return;
    }
    openEntry(switch (place) {
      .desktop => files.desktop,
      .documents => files.documents,
      .pictures => files.pictures,
      .downloads => files.downloads,
    });
  }

  /// UI 使用虚拟时区。应用运行时长、文件时间不随调整时区而改变。
  DateTime get localNow => prefs.localTime(now());
  Size nativeSize = Size.zero;
  final DesktopPreferences prefs;
  late final VirtualDevice device = VirtualDevice(
    prefs,
    now,
    onRestartNeeded: () => notice('需要重启', '请重启示例桌面以完成更新。', source: .settings),
  );
  final FileStore files;
  final windows = WinWindowManager();
  final panel = ValueNotifier(ShellPanel.none);
  final screen = ValueNotifier(SessionScreen.desktop);
  final alerts = ValueNotifier<List<SessionAlert>>([]);
  final toast = ValueNotifier<SessionAlert?>(null);
  final preview = ValueNotifier<DeskApp?>(null);
  final peek = ValueNotifier<WinWindowPeek?>(null);
  final draggingApp = ValueNotifier<DeskApp?>(null);
  List<DeskApp>? _taskOrder;
  Timer? _previewTimer;
  Timer? _peekTimer;
  double previewCenter = 0;
  final desktopFocus = FocusNode(debugLabel: '桌面图标');
  FilePasteTarget? Function()? desktopPasteTarget;

  /// 非文件窗口或只读位置只恢复剪贴板，不会意外地向底下的桌面写入。
  FilePasteTarget? get pasteTarget {
    final active = windows.active;
    if (active == null) return desktopPasteTarget?.call();
    final id = active.id;
    return id is AppInstance ? id.pasteTarget?.call() : null;
  }

  final shellFocus = FocusNode(debugLabel: '桌面外壳');
  final List<DeskApp> recentApps = [];
  final Map<DeskApp, int> launches = {};
  final Map<DeskApp, Duration> runTime = {};
  DateTime started;
  bool _powerPending = false;
  bool _disposed = false;
  DateTime? _historySince;

  /// 服务与进程策略的生命周期属于桌面会话，不属于某个监视窗口。
  late final taskSystem = TaskSystem(allocatePid);
  late final calendar = DesktopAgenda(
    now: () => localNow,
    clockChanges: prefs,
    onReminder: (event) {
      if (!_disposed && screen.value != .off && prefs.installed(.calendar)) {
        notice(
          '日历 · ${event.clock}',
          event.place.isEmpty ? event.title : '${event.title} · ${event.place}',
          source: .calendar,
        );
      }
    },
  );
  final List<String> runHistory = [];
  final List<String> fileSearchHistory = [];

  /// 只保留明确提交的查询，不把每个输入法中间状态记入历史。
  void rememberFileSearch(String value) {
    final term = value.trim();
    if (!prefs.keepSearchHistory || term.isEmpty) return;
    fileSearchHistory
      ..removeWhere((s) => s.toLowerCase() == term.toLowerCase())
      ..insert(0, term);
    if (fileSearchHistory.length > 12) fileSearchHistory.removeLast();
  }

  /// 示例浏览器仅保存当前桌面内的页面标识；没有宿主浏览器或磁盘数据。
  final favoritePages = <String>[];
  final pageHistory = <({String route, DateTime time})>[];

  /// 收藏跟随虚拟文件身份，移动、改名和从回收站还原不会丢掉标记。
  final favoritePictures = ValueNotifier<Set<int>>(const {});
  int _nextPid = 4200;
  int allocatePid() => _nextPid += 4;
  String initialQuery = '';
  bool initialEditActions = false;

  /// 窗口使用工作区局部坐标；整桌截图等跨层操作另需工作区在屏幕中的原点。
  Rect workBounds = Rect.zero;
  Size get workArea => workBounds.size;

  static DesktopSession of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SessionScope>();
    if (scope == null) throw FlutterError('当前页面不在桌面会话内。');
    return scope.session;
  }

  Iterable<AppInstance> get instances => windows.windows.map((w) => w.id).whereType<AppInstance>();
  Iterable<AppInstance> running(DeskApp app) => instances.where((i) => i.app == app);

  /// 进程列表、退出确认和文件关联始终看全部实例。只有任务栏和窗口切换按桌面范围过滤。
  Iterable<AppInstance> get taskbarInstances => prefs.showAllDesktopTasks
      ? instances
      : windows.currentWorkspace.windows.map((w) => w.id).whereType<AppInstance>();
  Iterable<AppInstance> taskGroup(DeskApp app) => taskbarInstances.where((i) => i.app == app);

  /// 默认固定项在前，其他应用按首次打开顺序排列。拖动运行项可以换序，但不会擅自固定。
  List<DeskApp> get taskbarApps {
    final visible = {...prefs.pinnedTasks, ...taskbarInstances.map((i) => i.app)};
    return [
      if (_taskOrder case final order?)
        for (final app in order)
          if (visible.remove(app)) app,
      ...visible,
    ];
  }

  void reorderTask(DeskApp app, {DeskApp? target, required bool pin}) {
    if (!prefs.installed(app)) return;
    if (app == target) {
      if (pin && !prefs.pinnedTasks.contains(app)) prefs.pinTask(app, true);
      return;
    }
    final items = taskbarApps;
    final index = target == null ? items.length : items.indexOf(target);
    if (index < 0 || !items.contains(app) && !pin) return;
    items.remove(app);
    items.insert(index.clamp(0, items.length), app);
    _taskOrder = items;
    prefs.update((p) {
      final pinned = {...p.pinnedTasks, if (pin) app};
      p.pinnedTasks
        ..clear()
        ..addAll(items.where(pinned.contains));
    });
  }

  /// 数字快捷键和任务栏单击共用打开、还原、最小化与分组切换规则。
  /// 提供预览锚点时显示窗口列表；键盘和 Ctrl+左键按创建顺序在组内轮换。
  void pressTask(DeskApp app, {double? previewAt, bool newWindow = false}) {
    final items = taskGroup(app).toList();
    final canMinimize = panel.value == .none;
    dismiss();
    if (items.isEmpty || newWindow || _source(app, null) != null && items.every((i) => i.machine == null)) {
      launch(app, newWindow: true);
      return;
    }
    final active = items.indexWhere((i) => i.window.active);
    if (items.length > 1 && previewAt != null) {
      hoverTask(app, previewAt, immediate: true);
    } else if (items.length == 1 && active == 0 && canMinimize) {
      items.single.window.minimize();
    } else {
      items[(active + 1) % items.length].window.activate();
    }
  }

  /// 按实际使用而不是绘制次序切换，置顶的工具窗口不会一直占据第二个位置。
  List<WinWindow> get switchOrder =>
      windows.recent.where((w) => prefs.switchAllDesktopWindows || w.onCurrentWorkspace).toList();

  String desktopName(WinWorkspace space) =>
      space.name.isEmpty ? '桌面 ${windows.workspaces.indexOf(space) + 1}' : space.name;

  Duration _duration(AppInstance instance) {
    final start = _historySince != null && _historySince!.isAfter(instance.started) ? _historySince! : instance.started;
    final elapsed = now().difference(start);
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  /// 已关闭与当前仍在运行的所有窗口的累计时间；清空历史记录不会终止已有窗口。
  Duration appDuration(DeskApp app) => !prefs.trackUsage
      ? Duration.zero
      : running(app).fold(runTime[app] ?? Duration.zero, (time, item) => time + _duration(item));

  void clearUsage() {
    launches.clear();
    runTime.clear();
    _historySince = now();
    device.wlan.reset();
  }

  /// 禁用时删除历史；重新启用时给仍在运行的窗口设立新的计时起点。
  void setUsageTracking(bool value) {
    if (value == prefs.trackUsage) return;
    prefs.update((p) {
      p.trackUsage = value;
      if (!value) p.showFrequent = false;
    });
    clearUsage();
  }

  void clearSearchHistory() {
    recentApps.clear();
    runHistory.clear();
    fileSearchHistory.clear();
    pageHistory.clear();
  }

  /// 搜索面板与索引统计共用范围。资源管理器在用户主动指定的文件夹内搜索不受影响。
  Iterable<Entry> indexedFiles(String query) => files.search(
    prefs.searchAll ? files.computer : files.profile,
    query,
    showHidden: prefs.showHidden,
    exclude: prefs.ignoredFolders,
  );

  /// 空查询只过滤最近的少数条目，不需要扫描整个磁盘来确认它们是否仍在索引范围内。
  Iterable<Entry> get recentFiles {
    final root = prefs.searchAll ? files.computer : files.profile;
    bool hidden(Entry e) => prefs.ignoredFolders.contains(e.id) || !prefs.showHidden && e.hidden;
    return files.recent.where((item) {
      if (hidden(item)) return false;
      var inside = false;
      for (final parent in item.ancestors) {
        if (hidden(parent)) return false;
        if (parent == root) inside = true;
      }
      return inside;
    });
  }

  /// 只在虚拟磁盘操作成功后刷新菜单和关联。已打开的应用必须由用户先关闭。
  void setInstalled(DeskApp app, bool installed) {
    if (!DesktopPreferences.optional.contains(app) || installed == prefs.installed(app)) return;
    if (!installed && running(app).isNotEmpty) throw FileProblem('请先关闭“${app.title}”的所有窗口。');
    files.setProgramAvailable(app.name, installed);
    if (!installed) recentApps.remove(app);
    prefs.install(app, installed);
  }

  /// 只登记内置映像。避免每次键入应用筛选条件或排序比较都重新扫描整棵文件树。
  late final _systemApps = <String, Entry>{
    for (final image in files.system.descendants)
      if (image.kind == .app && image.protected && image.target != null) image.target!: image,
  };
  Entry? applicationFile(DeskApp app) => files.program(app.name) ?? _systemApps[app.name];

  /// 拖放回调可能晚于开始菜单、源磁贴甚至整个桌面的销毁。结束后拒绝迟到的落点。
  void finishAppDrag() {
    if (!_disposed) draggingApp.value = null;
  }

  /// 悬停速览不执行“显示桌面”命令，不改动最小化记录；延迟到达时重新核对窗口。
  void beginPeek({WinWindow? window, bool keyboard = false}) {
    endPeek();
    if (!keyboard && window == null && !prefs.peekDesktop) return;
    void open() {
      if (_disposed || screen.value != .desktop || panel.value != .none || draggingApp.value != null) return;
      final app = preview.value;
      if (window != null && (window.closed || app == null || !taskGroup(app).any((a) => a.window == window))) {
        return;
      }
      peek.value = window == null ? const WinWindowPeek.desktop() : WinWindowPeek.window(window);
    }

    if (keyboard) {
      open();
    } else {
      _peekTimer = Timer(Duration(milliseconds: window == null ? 480 : 360), open);
    }
  }

  void endPeek() {
    _peekTimer?.cancel();
    _peekTimer = null;
    if (!_disposed) peek.value = null;
  }

  /// 进入任务按钮后延迟展开；向上移入缩略图时取消关闭，不依赖周期轮询。
  void hoverTask(DeskApp app, double center, {bool immediate = false}) {
    endPeek();
    _previewTimer?.cancel();
    void open() {
      if (panel.value != .none || draggingApp.value != null || taskGroup(app).isEmpty) return;
      previewCenter = center;
      preview.value = app;
    }

    if (immediate) {
      open();
    } else {
      _previewTimer = Timer(Duration(milliseconds: preview.value == null ? 440 : 100), open);
    }
  }

  void retainPreview() => _previewTimer?.cancel();

  void leaveTask() {
    endPeek();
    _previewTimer?.cancel();
    if (preview.value != null) _previewTimer = Timer(const Duration(milliseconds: 260), () => preview.value = null);
  }

  void show(ShellPanel target, {String query = '', bool editActions = false}) {
    if (target == .game && (!prefs.gameBar || screen.value != .desktop)) return;
    endPeek();
    _previewTimer?.cancel();
    initialQuery = query;
    initialEditActions = target == .notifications && editActions;
    preview.value = null;
    toast.value = null;
    panel.value = target;
  }

  void toggle(ShellPanel target) {
    if (panel.value == target) {
      dismiss();
    } else {
      show(target);
    }
  }

  void dismiss() {
    endPeek();
    _previewTimer?.cancel();
    preview.value = null;
    panel.value = .none;
  }

  void resume() {
    final state = screen.value;
    if (state == .off) {
      _boot();
      return;
    }
    screen.value = state == .asleep && prefs.lockAfterSleep ? .locked : .desktop;
  }

  /// 先确认电源操作，再逐一询问未保存的编辑器。任一窗口取消便保留整个桌面。
  Future<bool> requestPower(BuildContext context, {bool shutdown = false}) async {
    if (_powerPending || _disposed || screen.value != .desktop) return false;
    _powerPending = true;
    try {
      final action = shutdown ? '关机' : '重启';
      final update = device.phase == .ready;
      dismiss();
      final yes = await WinDialog.confirm(
        context,
        title: shutdown ? '关闭示例桌面' : '重启示例桌面',
        message:
            '将关闭此桌面的所有窗口${update ? '并应用已下载的更新' : ''}。'
            '如有未保存的文档，将先询问是否保存。不会更改电脑的电源状态。',
        accept: action,
        destructive: true,
      );
      if (!yes || _disposed || screen.value != .desktop) return false;
      for (final task in instances.toList()) {
        final prepare = task.preparePower;
        if (!task.window.closed && prepare != null && !await prepare()) return false;
        if (_disposed || screen.value != .desktop) return false;
      }
      restart(shutdown: shutdown);
      return true;
    } finally {
      _powerPending = false;
    }
  }

  /// 仅在用户明确确认后重启本会话。保留虚拟文件和个性化首选项，不触及真实电脑。
  void restart({bool shutdown = false}) {
    dismiss();
    for (final w in windows.windows.toList()) {
      w.close(force: true);
    }
    files.clearClipboard(includeHistory: true, keepPinned: true);
    alerts.value = [];
    toast.value = null;
    taskSystem.reboot();
    device.applyRestart();
    if (device.savingStorage) {
      final expired = device.expired(files);
      if (expired.isNotEmpty) files.purge(expired);
    }
    if (shutdown) {
      screen.value = .off;
    } else {
      _boot();
    }
  }

  void _boot() {
    started = now();
    for (final app in prefs.startup.where(prefs.installed).toList()) {
      launch(app);
    }
    screen.value = .locked;
  }

  /// 从任务栏、开始或文件关联启动。默认复用窗口；显式新建时只允许多实例应用。
  WinWindow launch(DeskApp app, {Entry? file, String? page, bool newWindow = false}) {
    if (!prefs.installed(app)) {
      final settings = launch(.settings, page: 'features');
      notice('${app.title} 未安装', '请在可选功能中重新安装此应用。', source: .settings);
      return settings;
    }
    dismiss();
    screen.value = .desktop;
    final source = _source(app, file);
    if (source != null) file = null;
    final existing = windows.stack.reversed
        .where((w) => !app.multiple || file != null || w.onCurrentWorkspace)
        .map((window) => window.id)
        .whereType<AppInstance>()
        .where((instance) => identical(instance.machine, source))
        .where((instance) => instance.app == app && (file == null || file == instance.file || !app.multiple))
        .where((instance) => app != .controls || instance.route.value == page)
        .firstOrNull;
    if (existing != null && (!newWindow || !app.multiple)) {
      if (page != null || app == .run) existing.route.value = page;
      existing.window.activate();
      return existing.window;
    }
    final instance = AppInstance(app, allocatePid(), now(), file: file, machine: source, page: page);
    final content = buildContent(this, instance);
    instance._release = content.onClosed;
    if (prefs.keepSearchHistory) {
      recentApps
        ..remove(app)
        ..insert(0, app);
    }
    if (prefs.trackUsage) launches[app] = (launches[app] ?? 0) + 1;
    device.wlan.opened(app);
    final run = app == .run;
    final size = run && prefs.textScale > 1
        ? Size(app.initialSize.width, app.initialSize.height + 125 * (prefs.textScale - 1))
        : content.initialSize ?? app.initialSize;
    final compact = workArea.width > 0 && workArea.width < 600;
    // 构建客户区时不执行应用逻辑，窗口句柄会在 Flutter 挂载内容前赋值。
    final window = windows.open(
      id: instance,
      title: content.title ?? app.title,
      child: content.child,
      caption: content.caption,
      titleBar: content.titleBar,
      icon: content.icon ?? app.icon(16),
      size: size,
      minimumSize: app.minimumSize,
      resizable: !run,
      mode: !run && (compact || prefs.tabletMode) ? .maximized : .normal,
      position: run && page != 'new-task' ? Offset(16, workArea.height - size.height - 16) : null,
      canClose: () => instance.mayClose?.call() ?? true,
      onClosed: () {
        if (prefs.trackUsage) runTime[app] = (runTime[app] ?? Duration.zero) + _duration(instance);
        device.wlan.closed(app);
        if (peek.value?.target == instance.window) endPeek();
        taskSystem.forget(instance.pid);
        instance._dispose();
        if (preview.value == app && taskGroup(app).isEmpty) preview.value = null;
      },
    );
    instance.window = window;
    return window;
  }

  /// 只能打开模拟磁盘中的条目；.exe 和快捷方式也必须在当前目录的白名单里。
  void openEntry(Entry item, {DeskApp? using}) {
    if (!files.available(item)) return;
    if (item.browsable) {
      launch(.explorer, file: item, newWindow: true);
      return;
    }
    files.visit(item);
    if (item.kind == .app || item.kind == .shortcut) {
      final target = DeskApp.values.where((app) => app.name == item.target).firstOrNull;
      if (target == null) {
        final linked = files.resolve(item.target ?? '');
        if (linked != null && linked.kind != .shortcut) {
          openEntry(linked);
        } else {
          notice('无法打开该快捷方式', '目标不存在或不属于本桌面。');
        }
        return;
      }
      launch(target);
    } else {
      final app = using != null && prefs.handlers(item.kind).contains(using) ? using : prefs.defaultHandler(item.kind);
      if (app == .edge) {
        launch(.edge, page: 'file:${item.id}');
      } else {
        launch(app ?? .notepad, file: item);
      }
    }
  }

  /// “运行”和“新建任务”共用解析；绝不调用 Process.start 或系统 shell。
  bool execute(String command) {
    final typed = command.trim();
    final key = typed.toLowerCase();
    if (key.isEmpty) return false;
    final file = files.resolve(typed);
    final withFile = RegExp(r'^(explorer|notepad)(?:\.exe)?\s+(.+)$').firstMatch(key);
    if (key.startsWith('ms-settings:')) {
      final id = key.substring('ms-settings:'.length);
      final page = SettingPage.byId(id);
      if (id.isNotEmpty && page == null) return false;
      launch(.settings, page: page?.name ?? 'home');
    } else if (file != null) {
      if (!files.available(file)) return false;
      openEntry(file);
    } else if (withFile != null) {
      final arg = withFile[2]!;
      final select = arg.startsWith('/select,');
      final target = files.resolve(select ? arg.substring(8) : arg);
      if (target == null || !files.available(target)) return false;
      if (withFile[1] == 'notepad') {
        if (select || target.kind != .text) return false;
        files.visit(target);
        launch(.notepad, file: target, newWindow: true);
      } else {
        if (select && target.parent == null) return false;
        launch(.explorer, file: target, page: select ? 'select' : null, newWindow: true);
      }
    } else {
      final name = key.endsWith('.exe') ? key.substring(0, key.length - 4) : key;
      final alias = <String, DeskApp>{
        'taskmgr': .tasks,
        'calc': .calculator,
        'control': .settings,
        'cmd': .terminal,
        'msedge': .edge,
        'explorer': .explorer,
      }[name];
      final app = alias ?? DeskApp.values.where((a) => a.score(key) == 0).firstOrNull;
      if (app == null || app == .run) return false;
      launch(app, newWindow: true);
    }
    if (prefs.keepSearchHistory) {
      runHistory
        ..removeWhere((item) => item.toLowerCase() == key)
        ..insert(0, typed);
      if (runHistory.length > 25) runHistory.removeLast();
    }
    return true;
  }

  void notice(String title, String text, {DeskApp? source}) {
    if (!prefs.notifications || prefs.disabledNotifications.contains(source)) return;
    final alert = (title: title, text: text, source: source, time: localNow);
    alerts.value = [alert, ...alerts.value.take(29)];
    final allowed = !prefs.focusAssist || prefs.focusPolicy == .priority && prefs.priorityApps.contains(source);
    if (prefs.banners && allowed && !prefs.gameMode && panel.value != .notifications) toast.value = alert;
  }

  /// 文件操作采用同一错误展示出口，保留原选择以便重试。
  T? attempt<T>(T Function() action) {
    try {
      return action();
    } on FileProblem catch (e) {
      notice('文件资源管理器', e.message, source: .explorer);
      return null;
    }
  }

  void dispose() {
    _disposed = true;
    _peekTimer?.cancel();
    _previewTimer?.cancel();
    for (final instance in instances.toList()) {
      instance._dispose();
    }
    desktopFocus.dispose();
    shellFocus.dispose();
    windows.dispose();
    taskSystem.dispose();
    panel.dispose();
    preview.dispose();
    peek.dispose();
    draggingApp.dispose();
    screen.dispose();
    toast.dispose();
    alerts.dispose();
    favoritePictures.dispose();
    calendar.dispose();
    device.dispose();
    prefs.dispose();
    files.dispose();
  }
}

class SessionScope extends InheritedNotifier<DesktopPreferences> {
  SessionScope({super.key, required this.session, required super.child}) : super(notifier: session.prefs);
  final DesktopSession session;
}
