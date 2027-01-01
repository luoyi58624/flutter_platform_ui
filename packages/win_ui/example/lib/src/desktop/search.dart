import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../files/store.dart';
import '../settings/catalog.dart';
import 'catalog.dart';
import 'session.dart';
import 'shell_button.dart';

enum _Filter {
  all('全部'),
  apps('应用'),
  files('文档'),
  settings('设置');

  const _Filter(this.title);
  final String title;
}

class _Result {
  const _Result(this.title, this.subtitle, this.icon, this.launch, {this.app, this.file});
  final String title, subtitle;
  final Widget Function(double size) icon;
  final VoidCallback launch;
  final DeskApp? app;
  final Entry? file;
}

/// 开始菜单输入与任务栏搜索使用同一个结果面板。搜索范围限制在本桌面。
class DesktopSearch extends StatefulWidget {
  const DesktopSearch({super.key});
  @override
  State<DesktopSearch> createState() => _SearchState();
}

class _SearchState extends State<DesktopSearch> {
  late DesktopSession session;
  final _field = GlobalKey<InputState>();
  final _focus = FocusNode(debugLabel: 'Windows 搜索');
  final _scroll = GlobalKey<ScrollState>();
  String? _query;
  _Filter _filter = .all;
  int _current = 0;
  List<_Result> _results = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    session = DesktopSession.of(context);
    if (_query == null) {
      _query = session.initialQuery;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _focus.requestFocus();
        _field.currentState?.setSelection(TextSelection.collapsed(offset: _query!.length));
      });
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  List<_Result> _find() {
    final query = _query!.trim();
    final apps = query.isEmpty
        ? {
            ...session.recentApps,
            ...[DeskApp.explorer, DeskApp.settings, DeskApp.tasks, DeskApp.notepad, DeskApp.calculator],
          }
        : DeskApp.search(query);
    final prefs = session.prefs;
    final files = query.isEmpty ? session.recentFiles : session.indexedFiles(query);
    final pages = query.isEmpty
        ? [SettingPage.display, SettingPage.background, SettingPage.colors, SettingPage.sound, SettingPage.update]
        : SettingPage.search(query);
    return [
      if (_filter == .all || _filter == .apps)
        for (final app in apps.where(prefs.installed).take(_filter == .all ? 5 : 12))
          _Result(app.title, '应用', app.icon, () => session.launch(app), app: app),
      if ((_filter == .all && query.isNotEmpty) || _filter == .settings)
        for (final page in pages.take(_filter == .all ? 3 : 18))
          _Result(
            page.title,
            '设置  ›  ${page.group.title}',
            (size) => Center(child: WinIcon(page.icon, size: size * .82)),
            () => session.launch(.settings, page: page.name),
          ),
      if ((_filter == .all || _filter == .files) && (query.isNotEmpty || session.prefs.showRecent))
        for (final file in files.take(_filter == .all ? 8 : 30))
          _Result(
            file.name,
            file.type,
            (size) => ShellIcon.entry(file, size: size),
            () => session.openEntry(file),
            file: file,
          ),
    ];
  }

  void _change({String? query, _Filter? filter}) {
    setState(() {
      _current = 0;
      _query = query ?? _query;
      _filter = filter ?? _filter;
    });
    _scroll.currentState?.jumpTo(0);
  }

  KeyEventResult _navigate(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent || (_field.currentState?.isComposing ?? false)) return .ignored;
    if (e.logicalKey == LogicalKeyboardKey.escape) {
      session.dismiss();
      return .handled;
    }
    if (_results.isEmpty) return .ignored;
    if (e.logicalKey == LogicalKeyboardKey.arrowUp || e.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() => _current = (_current + (e.logicalKey == LogicalKeyboardKey.arrowDown ? 1 : -1)) % _results.length);
      if (_scroll.currentState != null) {
        final view = _scroll.currentState!;
        final top = _current * 56.0;
        final bottom = top + 56;
        if (top < view.offset || bottom > view.offset + view.viewportDimension) {
          view.jumpTo((top < view.offset ? top : bottom - view.viewportDimension).clamp(0, view.maxScrollExtent));
        }
      }
      return .handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter) {
      _results[_current].launch();
      return .handled;
    }
    return .ignored;
  }

  Widget _row(int i, bool detail) {
    final result = _results[i];
    return ShellButton(
      key: ValueKey('result-$i'),
      onPressed: result.launch,
      height: 56,
      selected: i == _current,
      fill: i == _current
          ? Color.alphaBlend(
              session.prefs.accent.withValues(alpha: .44),
              Color(session.prefs.useDarkShell ? 0xff303030 : 0xffffffff),
            )
          : null,
      child: Row(
        children: [
          const SizedBox(width: 15),
          result.icon(26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(result.title),
                Text(result.subtitle, style: .new(fontSize: 12, color: session.prefs.shellInk.withValues(alpha: .72))),
              ],
            ),
          ),
          if (detail)
            WinCommandButton(
              width: 34,
              height: 50,
              tooltip: '查看详细信息',
              onPressed: () {
                setState(() => _current = i);
                _focus.requestFocus();
              },
              child: const WinIcon(.right, size: 12),
            ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _preview(_Result result) {
    final p = session.prefs;
    Widget action(WinSymbol symbol, String label, VoidCallback perform) => ShellButton(
      onPressed: perform,
      child: Row(
        children: [
          const SizedBox(width: 20),
          WinIcon(symbol),
          const SizedBox(width: 16),
          Expanded(child: Text(label)),
        ],
      ),
    );
    return Div(
      style: .new(bgColor: p.shellInk.withValues(alpha: .06)),
      child: Scroll(
        children: [
          Padding(
            padding: const .symmetric(vertical: 28),
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                Center(child: result.icon(54)),
                const SizedBox(height: 15),
                Padding(
                  padding: const .symmetric(horizontal: 13),
                  child: Text(result.title, style: .new(fontSize: 19, textAlign: .center)),
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const .symmetric(horizontal: 13),
                  child: Text(
                    result.file?.path ?? result.subtitle,
                    style: .new(fontSize: 12, color: p.shellInk.withValues(alpha: .7), textAlign: .center),
                  ),
                ),
                Padding(
                  padding: const .fromLTRB(15, 25, 15, 8),
                  child: Div(
                    style: .new(bgColor: p.shellInk.withValues(alpha: .16)),
                    child: const SizedBox(height: 1),
                  ),
                ),
                action(.share, '打开', result.launch),
                if (result.app case final app?) ...[
                  action(
                    p.pinnedStart.contains(app) ? .unpin : .pin,
                    p.pinnedStart.contains(app) ? '从“开始”屏幕取消固定' : '固定到“开始”屏幕',
                    () => p.pinTile(app, !p.pinnedStart.contains(app)),
                  ),
                  action(
                    p.pinnedTasks.contains(app) ? .unpin : .pin,
                    p.pinnedTasks.contains(app) ? '从任务栏取消固定' : '固定到任务栏',
                    () => p.pinTask(app, !p.pinnedTasks.contains(app)),
                  ),
                ],
                if (result.file?.parent case final parent?)
                  action(.folder, '打开文件所在的位置', () => session.openEntry(parent)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = session.prefs;
    _results = _find();
    _current = _current.clamp(0, math.max(0, _results.length - 1));
    return WinFlyoutSurface(
      key: const ValueKey('search-panel'),
      dark: p.useDarkShell,
      translucent: p.transparency,
      color: p.shellTint,
      child: LayoutBuilder(
        builder: (context, box) {
          final detail = box.maxWidth >= 580;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (box.maxHeight >= 185)
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      const SizedBox(width: 6),
                      for (final type in _Filter.values)
                        ShellButton(
                          width: box.maxWidth < 335 ? 46 : 58,
                          height: 48,
                          onPressed: () {
                            _change(filter: type);
                            _focus.requestFocus();
                          },
                          child: Div(
                            style: .new(
                              border: .only(
                                borderBottom: .new(
                                  borderWidth: 3,
                                  borderColor: type == _filter ? p.accent : const Color(0x00000000),
                                ),
                              ),
                            ),
                            child: Center(child: Text(type.title)),
                          ),
                        ),
                      const Spacer(),
                      WinCommandButton(
                        width: 44,
                        height: 42,
                        tooltip: '关闭搜索',
                        onPressed: session.dismiss,
                        child: const WinIcon(.close),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (box.maxHeight >= 220)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 0, 10),
                              child: Text(_query!.isEmpty ? '建议' : '最佳匹配', style: .new(fontWeight: .w600)),
                            ),
                          Expanded(
                            child: _results.isEmpty
                                ? const Padding(padding: EdgeInsets.all(16), child: Text('没有找到匹配的结果。'))
                                : Scroll(
                                    key: _scroll,
                                    children: [
                                      VirtualList.builder(
                                        itemCount: _results.length,
                                        itemExtent: 56,
                                        itemBuilder: (_, i) => _row(i, detail),
                                      ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                    if (detail && _results.isNotEmpty)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
                          child: _preview(_results[_current]),
                        ),
                      ),
                  ],
                ),
              ),
              Input(
                key: _field,
                focusNode: _focus,
                autofocus: true,
                themeData: WinInputThemeData(
                  clearable: true,
                  prefix: const WinIcon(.search, size: 19, color: Color(0xff555555)),
                ),
                value: _query,
                placeholder: '在这里输入你要搜索的内容',
                style: const Style(height: 42, fontSize: 15, padding: EdgeInsets.symmetric(horizontal: 13)),
                onChanged: (text) => _change(query: text),
                onKeyEvent: _navigate,
                onSubmitted: (_) {
                  if (_results.isNotEmpty) _results[_current].launch();
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
