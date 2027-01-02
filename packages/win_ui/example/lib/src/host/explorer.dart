import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:win_example/src/ui.dart';

import '../desktop/catalog.dart';
import '../desktop/menu.dart';
import '../desktop/session.dart';
import 'control.dart';
import 'folder.dart';
import 'machine.dart';
import 'window.dart';

part 'entries.dart';
part 'file_actions.dart';
part 'locations.dart';

/// 本机资源管理器。只接收本机数据源，不接收 FileStore 或虚拟文件命令。
class const HostExplorer({super.key, required final MachineSource source, final String? reveal})
    extends StatefulWidget {
  static WindowContent open(AppInstance instance) => .new(
    title: instance.machine is MachineControl ? '文件资源管理器 · 本机' : '文件资源管理器 · 本机（只读）',
    child: HostExplorer(source: instance.machine!, reveal: instance.route.value),
  );

  @override
  State<HostExplorer> createState() => _ExplorerState();
}

class _ExplorerState extends HostWindowState<HostExplorer> {
  @override
  MachineSource get source => widget.source;
  late final model = HostFolder(source, reveal: widget.reveal);
  final _pathKey = GlobalKey<InputState>();
  final _path = ValueNotifier('');
  final _pathFocus = FocusNode(debugLabel: '本机地址');
  final _searchFocus = FocusNode(debugLabel: '本机筛选');
  // 主页面自带方向键处理器，不能让表格继承已被移除的主页面回调。
  final _home = FocusNode(debugLabel: '本机位置');
  final _list = FocusNode(debugLabel: '本机文件列表');
  bool _editing = false;
  bool _invalid = false;
  double _width = 194;
  ({int ticket, String folder, int count})? _undo;

  @override
  void visibilityChanged(bool shown) => model.setVisible(shown);

  @override
  void dispose() {
    model.dispose();
    _path.dispose();
    _pathFocus.dispose();
    _searchFocus.dispose();
    _home.dispose();
    _list.dispose();
    super.dispose();
  }

  void _edit() {
    _path.value = model.path ?? '此电脑';
    setState(() {
      _editing = true;
      _invalid = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_editing || !window.active) return;
      _pathFocus.requestFocus();
      _pathKey.currentState?.selectAll();
    });
  }

  void _navigate(String? path) {
    if (!model.open(path)) {
      setState(() => _invalid = true);
      _pathKey.currentState?.selectAll();
      return;
    }
    if (_editing) setState(() => _editing = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final focus = model.path == null ? _home : _list;
      if (mounted && window.active && focus.context != null) focus.requestFocus();
    });
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (!window.active || event is! KeyDownEvent) return .ignored;
    final key = event.logicalKey;
    final keys = HardwareKeyboard.instance;
    if (key == .f5) {
      model.refresh();
    } else if (keys.isControlPressed && key == .keyL || keys.isAltPressed && key == .keyD) {
      _edit();
    } else if (keys.isControlPressed && key == .keyF) {
      _searchFocus.requestFocus();
    } else if (key == .escape && _editing) {
      setState(() => _editing = false);
    } else if (_pathFocus.hasFocus || _searchFocus.hasFocus) {
      return .ignored;
    } else if (keys.isAltPressed && key == .arrowLeft || key == .backspace) {
      model.back();
    } else if (keys.isAltPressed && key == .arrowRight) {
      model.forward();
    } else if (keys.isAltPressed && key == .arrowUp) {
      model.up();
    } else if (control != null && _fileKey(key, keys)) {
      return .handled;
    } else {
      return .ignored;
    }
    return .handled;
  }

  List<({String name, String? path})> get _trail {
    final parts = <({String name, String? path})>[(name: '此电脑', path: null)];
    final path = model.path;
    if (path == null) return parts;
    var current = path.substring(0, 3);
    final drive = model.locations.where((e) => e.drive && e.path == current).firstOrNull;
    parts.add((name: drive?.name ?? current, path: current));
    if (path.length > 3) {
      for (final part in path.substring(3).split('\\')) {
        current = LocalPath.child(current, part);
        parts.add((name: part, path: current));
      }
    }
    return parts;
  }

  Widget _address(double height) {
    if (_editing) {
      void submit(String value) => _navigate(value == '此电脑' ? null : value);
      return Input(
        key: _pathKey,
        focusNode: _pathFocus,
        autofocus: true,
        modelValue: _path,
        themeData: WinInputThemeData(
          prefix: const ShellIcon('computer', size: 16),
          error: _invalid,
          suffix: _invalid ? const Tooltip(message: '请输入本地绝对路径，例如 D:\\', child: WinIcon(.info)) : null,
        ),
        onChanged: (_) {
          if (_invalid) setState(() => _invalid = false);
        },
        onBlur: (_) {
          if (mounted && _editing) setState(() => _editing = false);
        },
        onKeyEvent: (_, event) {
          final input = _pathKey.currentState;
          if (event is! KeyDownEvent || input == null || !input.editingValue.value.composing.isCollapsed) {
            return .ignored;
          }
          if (event.logicalKey != .enter && event.logicalKey != .numpadEnter) return .ignored;
          // 无效地址保留输入连接与草稿，避免默认 done 先收起编辑框。
          submit(input.text);
          return .handled;
        },
        onSubmitted: submit,
        style: WinBreadcrumb.editorStyle(height: height, fontSize: 13),
      );
    }
    return Div(
      style: .new(
        options: WinComponents.nativeEdges,
        clipBehavior: .hardEdge,
        height: height,
        border: .all(borderColor: .new(dark ? 0xff676767 : 0xffa0a0a0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: WinBreadcrumb(
              key: const ValueKey('host-address'),
              height: height,
              fontSize: 13,
              onEdit: _edit,
              leading: ShellIcon(model.path == null ? 'computer' : 'folder', size: 16),
              items: [for (final part in _trail) .new(label: part.name, onPressed: () => _navigate(part.path))],
            ),
          ),
          WinCommandButton(
            key: const ValueKey('host-refresh'),
            tooltip: '刷新 (F5)',
            style: .new(width: 26, height: height),
            onPressed: model.refresh,
            child: WinIcon(.refresh, size: 14, color: ink),
          ),
        ],
      ),
    );
  }

  Widget _toolbar(double width) {
    final height = math.max(26.0, MediaQuery.textScalerOf(context).scale(13) * 1.35 + 6).ceilToDouble();
    final narrow = width < 510;
    Widget action(String name, WinSymbol symbol, VoidCallback? run) => WinCommandButton(
      tooltip: name,
      style: .new(width: 30, height: height),
      onPressed: run,
      child: WinIcon(symbol, size: 17, color: ink),
    );
    return Padding(
      padding: const .fromLTRB(3, 6, 8, 6),
      child: Row(
        children: [
          action('后退 (Alt+←)', .back, model.canBack ? model.back : null),
          if (!narrow) action('前进 (Alt+→)', .forward, model.canForward ? model.forward : null),
          action('向上一级 (Alt+↑)', .parent, model.path == null ? null : model.up),
          const SizedBox(width: 3),
          Expanded(key: const ValueKey('host-address-frame'), child: _address(height)),
          if (!narrow || !_editing) ...[
            SizedBox(width: narrow ? 5 : 10),
            SizedBox(
              width: (width * .235).clamp(75, 310),
              child: Input(
                key: ValueKey('host-filter-${model.route}'),
                value: model.query,
                focusNode: _searchFocus,
                placeholder: narrow
                    ? '筛选'
                    : model.path == null
                    ? '筛选此电脑'
                    : '筛选当前文件夹',
                themeData: WinInputThemeData(
                  clearable: true,
                  suffix: model.query.isEmpty ? WinIcon(.search, size: 15, color: ink) : null,
                ),
                onChanged: model.search,
                style: .new(height: height, fontSize: 13, lineHeight: 1.35, padding: const .symmetric(horizontal: 5)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _body(double width) {
    Widget body;
    if (model.error case final message?) {
      body = Center(
        child: Padding(
          padding: const .all(12),
          child: Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: .center,
            children: [
              Text(message, style: .new(color: muted)),
              WinHyperlink('重试', onPressed: model.refresh),
            ],
          ),
        ),
      );
    } else if (model.path == null) {
      body = _Home(owner: this);
    } else {
      body = _Entries(key: ValueKey(model.route), owner: this, active: window.active);
    }
    if (width < 500) return body;
    return WinSplitView(
      extent: _width,
      minimum: 110,
      minimumRemaining: 265,
      resetExtent: 194,
      onChanged: (v) => setState(() => _width = v),
      pane: _Locations(owner: this),
      child: body,
    );
  }

  Widget _commands() => MenuBar(
    style: .new(vars: {Tokens.menuBarItem: WinMenuBarThemeData(globalShortcuts: window.active && !busy)}),
    items: [
      .new(
        title: '文件(F)',
        children: [
          .new(title: '新建窗口(N)', onPressed: () => session.launch(.explorer, newWindow: true)),
          if (control != null && model.path != null) ...[_newMenu, const .divider()],
          .new(title: '关闭(C)', onPressed: window.close),
        ],
      ),
      if (control != null && model.path != null)
        .new(
          title: '编辑(E)',
          children: [
            ..._editMenu(),
            const .divider(),
            .new(title: '全选(A)', onPressed: model.selectAll),
          ],
        ),
      .new(
        title: '查看(V)',
        children: [
          .new(title: '隐藏的项目(H)', selected: model.showHidden, onPressed: model.toggleHidden),
          const .divider(),
          .new(title: '刷新(R)', onPressed: model.refresh),
        ],
      ),
      .new(
        title: '转到(G)',
        children: [
          .new(title: '此电脑', onPressed: () => _navigate(null)),
          .new(title: '地址栏', onPressed: _edit),
          for (final location in model.locations)
            .new(
              title: location.name,
              leading: ShellIcon(location.icon, size: 16),
              onPressed: () => _navigate(location.path),
            ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Focus(
    autofocus: true,
    onKeyEvent: _key,
    child: Div(
      style: .new(bgColor: paper, color: ink),
      child: LayoutBuilder(
        builder: (context, box) => ListenableBuilder(
          listenable: model,
          builder: (context, _) {
            final count = model.path == null ? _matchingLocations.length : model.rows.length;
            return Column(
              crossAxisAlignment: .stretch,
              children: [
                if (box.maxHeight > 176) _commands(),
                if (control != null && model.path != null && box.maxHeight > 235) _fileBar(box.maxWidth),
                _toolbar(box.maxWidth),
                Expanded(child: _body(box.maxWidth)),
                WinStatusBar(
                  message: Text(
                    busy
                        ? '正在处理…'
                        : model.loading
                        ? '正在读取…'
                        : model.error != null
                        ? '无法读取'
                        : model.selection.isEmpty
                        ? '$count 个项目'
                        : '$count 个项目     已选择 ${model.selection.length} 个项目',
                    style: const .new(fontSize: 12, maxLines: 1, textOverflow: .ellipsis),
                  ),
                  parts: [
                    if (model.manualRefresh) const .new(126, Text('按 F5 手动刷新')),
                    if (control == null) const .new(86, Text('本机 · 只读')) else const .new(76, Text('本机文件')),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    ),
  );

  List<HostLocation> get _matchingLocations {
    final query = model.query.trim().toLowerCase();
    return model.locations.where((e) => e.name.toLowerCase().contains(query)).toList();
  }
}
