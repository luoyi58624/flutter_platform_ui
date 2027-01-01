import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../desktop/menu.dart';
import '../desktop/session.dart';
import 'catalog.dart';
import 'model.dart';
import 'resource_data.dart';

part 'resource_charts.dart';
part 'resource_table.dart';

/// 从任务管理器、开始菜单、运行和 System32 中打开的同一个资源监视器窗口。
class const ResourcesApp({super.key, required final AppInstance instance, required final TaskMonitor monitor})
    extends StatefulWidget {
  static WindowContent open(DesktopSession session, AppInstance instance) {
    final monitor = TaskMonitor(session);
    return WindowContent(
      child: ResourcesApp(instance: instance, monitor: monitor),
      onClosed: monitor.dispose,
    );
  }

  @override
  State<ResourcesApp> createState() => _ResourcesState();
}

class _ResourcesState extends State<ResourcesApp> {
  TaskMonitor get monitor => widget.monitor;
  DesktopSession get session => monitor.session;
  WinWindow get window => widget.instance.window;
  late final report = ResourceReport(monitor);
  final _popup = GlobalKey<PopupState>();
  final _body = GlobalKey<ScrollState>(), _charts = GlobalKey<ScrollState>();
  final _views = <(MonitorPage, MonitorSection), _TableView>{};
  final _folded = {..._defaults};
  static const _defaults = <(MonitorPage, MonitorSection)>{
    (.overview, .disk),
    (.overview, .network),
    (.overview, .memory),
    (.cpu, .services),
    (.cpu, .modules),
    (.network, .ports),
  };
  MonitorPage page = .overview;
  Rate rate = .normal;
  _ChartSize _size = .normal;
  bool _graphs = true, _narrowGraphs = false, _visible = false;
  double _width = 219;
  Timer? _timer;
  Record? _menuState;
  late MenuBar _menuBar;
  MonitorLine? _contextLine;
  MonitorSection? _contextSection;

  bool get dark => session.prefs.dark;
  bool get contrast => MediaQuery.highContrastOf(context);
  Color get ink => session.prefs.foreground;
  Color get chrome => Color(dark ? 0xff333333 : 0xfff0f0f0);
  Color get paper => Color(dark ? 0xff292929 : 0xffffffff);
  Color get edge => contrast ? ink : Color(dark ? 0xff686868 : 0xff878787);
  double get font => MediaQuery.textScalerOf(context).scale(12);

  @override
  void initState() {
    super.initState();
    monitor.addListener(_refresh);
    widget.instance.route.addListener(_route);
    _route();
  }

  void _route() {
    final name = widget.instance.route.value;
    if (name == null) return;
    final target = MonitorPage.values.where((p) => p.name == name).firstOrNull;
    if (target != null) _changePage(target);
    widget.instance.route.value = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    DesktopSession.of(context);
    WinWindow.of(context);
    final visible = TickerMode.valuesOf(context).enabled;
    if (_visible != visible) {
      _visible = visible;
      _clock();
    }
  }

  void _refresh() {
    if (mounted && !window.closed) setState(report.sync);
  }

  void _clock() {
    _timer?.cancel();
    _timer = null;
    if (!_visible || window.closed || rate == .paused) return;
    _timer = Timer.periodic(Duration(milliseconds: rate.milliseconds), (_) {
      if (window.visible && _popup.currentState?.isOpen != true) monitor.sample(rate);
    });
  }

  void _setRate(Rate value) {
    setState(() => rate = value);
    _clock();
  }

  void _sample() => monitor.sample(rate, manual: true);

  void _setChartSize(_ChartSize size) => setState(() => _size = size);

  void _changePage(MonitorPage next) {
    if (next == page) return;
    _popup.currentState?.close();
    for (final scroll in [_body, _charts]) {
      scroll.currentState?.jumpTo(0);
    }
    setState(() => page = next);
  }

  void _filter(Iterable<int> pids, bool value) => setState(() => report.toggle(pids, value));

  void _toggleCharts(bool narrow) => setState(() {
    if (narrow) {
      _narrowGraphs = !_narrowGraphs;
    } else {
      _graphs = !_graphs;
    }
  });

  void _details(MonitorLine row) {
    if (row.process case final p?) {
      if (monitor.processes.any((info) => info.pid == p.pid)) session.launch(.tasks, page: 'pid:${p.pid}');
    } else if (row.values.first case final String address) {
      final disk = address == 'C:' ? session.files.system : session.files.data;
      session.launch(.explorer, file: disk);
    }
  }

  void _menu(MonitorSection section, MonitorLine line, Offset position) {
    _contextLine = line;
    _contextSection = section;
    _popup.currentState?.open(position: position);
  }

  List<MenuItem> _rowCommands() {
    final row = _contextLine;
    final fields = _contextSection?.columns;
    if (row == null || fields == null) return [];
    final p = row.process;
    return [
      if (p != null) ...[
        MenuItem(
          title: '筛选此进程(F)',
          selected: report.checked.contains(p.pid),
          onPressed: () => _filter([p.pid], !report.checked.contains(p.pid)),
        ),
        MenuItem(title: '转到详细信息(D)', onPressed: () => _details(row)),
        if (p.service case final service?) ...[
          const MenuItem.divider(),
          MenuItem(
            title: '停止服务(T)',
            disabled: service.locked,
            onPressed: () {
              if (monitor.pidFor(service) == p.pid) monitor.setService(service, false);
            },
          ),
          MenuItem(
            title: '重新启动服务(R)',
            disabled: !monitor.system.canStart(service),
            onPressed: () {
              if (monitor.pidFor(service) == p.pid) monitor.setService(service, true, restart: true);
            },
          ),
        ] else
          MenuItem(title: '结束进程(E)', disabled: p.locked || p.pid == widget.instance.pid, onPressed: () => _end(p)),
      ] else
        MenuItem(title: '打开(O)', onPressed: () => _details(row)),
      const MenuItem.divider(),
      MenuItem(
        title: '复制(C)',
        onPressed: () => Clipboard.setData(
          ClipboardData(text: [for (final (i, field) in fields.indexed) row.text(i, field)].join('\t')),
        ),
      ),
    ];
  }

  Future<void> _end(ProcessInfo p) async {
    if (p.locked || p.pid == widget.instance.pid) return;
    final yes = await WinDialog.confirm(
      context,
      title: '资源监视器',
      message: '是否要结束“${p.executable}”进程？\n此操作仅影响示例桌面。',
      accept: '结束进程',
      destructive: true,
    );
    if (yes && mounted && !window.closed) monitor.end(TaskRow.single(p));
  }

  /// 采样值不属于命令状态；切换更新速度、过滤状态或布局时再刷新勾选和禁用项。
  MenuBar _commands(bool narrow) {
    final state = (window, window.active, rate, report.checked.isEmpty, narrow, narrow ? _narrowGraphs : _graphs);
    if (_menuState != state) {
      _menuBar = MenuBar(
        style: .new(vars: {Tokens.menuBarItem: WinMenuBarThemeData(globalShortcuts: window.active)}),
        items: _menus(narrow),
      );
      _menuState = state;
    }
    return _menuBar;
  }

  List<MenuItem> _menus(bool narrow) => [
    MenuItem(
      title: '文件(F)',
      children: [
        MenuItem(title: '打开任务管理器(T)', onPressed: () => session.launch(.tasks)),
        const MenuItem.divider(),
        MenuItem(title: '退出(X)', onPressed: window.close),
      ],
    ),
    MenuItem(
      title: '监视器(M)',
      children: [
        MenuItem(title: '开始监视(S)', disabled: rate != .paused, onPressed: () => _setRate(.normal)),
        MenuItem(title: '停止监视(T)', disabled: rate == .paused, onPressed: () => _setRate(.paused)),
        MenuItem(
          title: '更新速度(U)',
          children: [
            for (final choice in Rate.values)
              ShellMenu.choice(title: choice.label, selected: rate == choice, onPressed: () => _setRate(choice)),
          ],
        ),
        MenuItem(title: '立即刷新(R)', shortcut: const Shortcut(.f5), onPressed: _sample),
        const MenuItem.divider(),
        MenuItem(title: '清除筛选器(C)', disabled: report.checked.isEmpty, onPressed: () => setState(report.checked.clear)),
        MenuItem(title: '显示图表(G)', selected: narrow ? _narrowGraphs : _graphs, onPressed: () => _toggleCharts(narrow)),
        MenuItem(
          title: '还原默认视图(V)',
          onPressed: () => setState(() {
            _size = .normal;
            _width = 219;
            _graphs = true;
            _narrowGraphs = false;
            _views.removeWhere((pair, _) => pair.$1 == page);
            _folded
              ..removeWhere((pair) => pair.$1 == page)
              ..addAll(_defaults.where((pair) => pair.$1 == page));
          }),
        ),
      ],
    ),
    MenuItem(
      title: '帮助(H)',
      children: [
        MenuItem(
          title: '资源监视器帮助',
          onPressed: () => session.launch(.edge, page: 'edge://guide/resources'),
        ),
        MenuItem(
          title: '关于资源监视器(A)',
          onPressed: () => WinMessageBox.show(
            context,
            title: '关于资源监视器',
            message: '此处的进程、文件、服务、硬件和连接来自示例桌面。\n\n示例不读取宿主进程或建立网络连接。勾选映像名称可筛选其他表中的活动。',
          ),
        ),
      ],
    ),
  ];

  KeyEventResult _keys(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !window.active || _popup.currentState?.isOpen == true) return .ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed && event.logicalKey == LogicalKeyboardKey.tab) {
      final i = page.index + (keyboard.isShiftPressed ? -1 : 1);
      _changePage(MonitorPage.values[i % MonitorPage.values.length]);
    } else if (event.logicalKey == LogicalKeyboardKey.f5) {
      _sample();
    } else {
      return .ignored;
    }
    return .handled;
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.instance.route.removeListener(_route);
    monitor.removeListener(_refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Div(
    style: .new(fontSize: 12, lineHeight: 1.3, color: ink),
    child: Focus(
      autofocus: true,
      skipTraversal: true,
      onKeyEvent: _keys,
      child: Div(
        style: .new(bgColor: chrome),
        child: LayoutBuilder(
          builder: (_, box) {
            final narrow = box.maxWidth < 545;
            final charts = narrow ? _narrowGraphs : _graphs;
            final content = ContextMenu(
              popupKey: _popup,
              triggers: const {.longPress},
              getMenus: _rowCommands,
              child: WinScrollFrame(
                fixedTracks: const {.vertical},
                child: Scroll(
                  key: _body,
                  children: [
                    Column(
                      crossAxisAlignment: .stretch,
                      children: [
                        for (final section in page.sections)
                          Padding(
                            key: ValueKey((page, section)),
                            padding: const EdgeInsetsDirectional.only(end: 4, bottom: 1),
                            child: _section(section),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (box.maxHeight > 122)
                  Row(
                    children: [
                      Expanded(child: _commands(narrow)),
                      if (rate == .paused && box.maxWidth > 400)
                        const Padding(padding: .symmetric(horizontal: 6), child: Text('已停止监视')),
                    ],
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(5, 3, 5, 0),
                  child: Tabs<MonitorPage>(
                    value: page,
                    onChanged: (next) => _changePage(next!),
                    tabs: [
                      for (final p in MonitorPage.values)
                        TabItem(
                          value: p,
                          label: Text(
                            p.title,
                            key: ValueKey('res-tab-${p.name}'),
                            style: .new(color: ink, fontSize: 12, lineHeight: 1.25),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Div(
                    style: .new(
                      margin: const EdgeInsets.fromLTRB(5, 0, 5, 5),
                      padding: const .all(6),
                      bgColor: paper,
                      options: WinComponents.nativeLines,
                      border: .only(
                        borderLeft: .new(borderColor: edge),
                        borderRight: .new(borderColor: edge),
                        borderBottom: .new(borderColor: edge),
                      ),
                    ),
                    child: charts
                        ? narrow
                              ? _graphsPane(true)
                              : WinSplitView(
                                  trailing: true,
                                  minimum: 156,
                                  minimumRemaining: 288,
                                  extent: _width,
                                  resetExtent: 219,
                                  label: '调整图表宽度',
                                  onChanged: (v) => setState(() => _width = v),
                                  pane: _graphsPane(false),
                                  child: content,
                                )
                        : Row(
                            children: [
                              Expanded(child: content),
                              Div(
                                style: .new(alignment: .topCenter),
                                child: _graphToggle(narrow, false),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );

  Widget _section(MonitorSection part) {
    final id = (page, part);
    final view = _views.putIfAbsent(id, _TableView.new);
    final expanded = !_folded.contains(id);
    final initial = switch (part) {
      .cpu || .network || .disk || .memory when page == .overview => 226.0,
      .memory => 196.0,
      .disk => 125.0,
      .network || .traffic || .connections => 117.0,
      .services || .modules => 145.0,
      .storage => 74.0,
      _ => 179.0,
    };
    final minimum = math.max(80.0, font * 4.2 + 28);
    final height = math.max(view.height ?? initial, minimum);
    final panel = WinExpander.panel(
      key: ValueKey('res-${part.name}'),
      title: part.label(page),
      expanded: expanded,
      onChanged: (value) => setState(() {
        if (value) {
          _folded.remove(id);
        } else {
          _folded.add(id);
        }
      }),
      tools: part == .handles ? _search() : _summary(part),
      child: part == .physical
          ? _memoryBar()
          : SizedBox(
              height: height,
              child: expanded
                  ? _ResourceTable(
                      key: ObjectKey(view),
                      owner: this,
                      section: part,
                      view: view,
                      scale: math.max(1, font / 12),
                      rows: report.rows(part),
                    )
                  : null,
            ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        panel,
        if (expanded && part != .physical)
          WinSplitter(
            key: ValueKey('res-split-${part.name}'),
            axis: .vertical,
            label: '调整${part.label(page)}区域高度',
            extent: height,
            minimum: minimum,
            maximum: math.max(minimum, 960.0),
            resetExtent: initial,
            onChanged: (v) => setState(() => view.height = v),
          )
        else
          const SizedBox(height: 5),
      ],
    );
  }

  Widget _search() {
    final height = math.max(21.0, font * 1.4 + 4);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Flexible(
          child: SizedBox(
            width: 176,
            child: Input(
              key: const ValueKey('res-search'),
              placeholder: '搜索句柄',
              value: report.handleQuery,
              themeData: WinInputThemeData(
                clearable: true,
                suffix: report.handleQuery.isEmpty ? const WinIcon(.search, size: 13) : null,
              ),
              onChanged: (text) => setState(() => report.handleQuery = text),
              style: Style(
                height: height,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                fontSize: 12,
                lineHeight: 1.25,
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        WinCommandButton(
          style: .new(height: height, width: 23),
          tooltip: '刷新句柄',
          onPressed: _sample,
          child: const Center(child: WinIcon(.refresh, size: 14)),
        ),
      ],
    );
  }
}
