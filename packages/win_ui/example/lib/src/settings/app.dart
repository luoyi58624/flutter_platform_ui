import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../desktop/session.dart';
import 'catalog.dart';
import 'model.dart';
import 'pages.dart';

/// 桌面设置的窗口和路由。主页、搜索、详情和标题栏共享同一份历史。
class const SettingsApp({super.key, required final SettingsModel model}) extends StatefulWidget {
  static const paneWidth = 320.0, breakpoint = 800.0;
  static WindowContent open(DesktopSession session, AppInstance instance) {
    final model = SettingsModel(instance);
    return WindowContent(
      titleBar: WinTitleBarStyle.modern(
        background: ListenableBuilder(
          listenable: model,
          builder: (context, _) => LayoutBuilder(
            builder: (context, box) {
              final pane = model.page != null && box.maxWidth >= breakpoint;
              return Div(
                style: .new(bgColor: DesktopSession.of(context).prefs.surface),
                child: pane
                    ? Div(
                        style: .new(alignment: .centerLeft, width: '100%'),
                        child: SizedBox(
                          width: paneWidth,
                          height: double.infinity,
                          child: Div(style: .new(bgColor: WinNavigationView.paneColorOf(context))),
                        ),
                      )
                    : null,
              );
            },
          ),
        ),
      ),
      caption: ListenableBuilder(
        listenable: model,
        builder: (context, _) => model.canGoBack
            ? WinCommandButton(
                key: const ValueKey('settings-back'),
                tooltip: '后退',
                width: 40,
                height: 32,
                onPressed: model.back,
                child: const WinIcon(.back),
              )
            : const SizedBox.shrink(),
      ),
      child: WinFluent(child: SettingsApp(model: model)),
      onClosed: model.dispose,
    );
  }

  @override
  State<SettingsApp> createState() => _SettingsAppState();
}

class _SettingsAppState extends State<SettingsApp> {
  SettingsModel get model => widget.model;
  final _navigation = GlobalKey<WinNavigationViewState<SettingPage>>();
  final _search = GlobalKey<WinSearchBoxState<SettingPage>>();
  final _root = FocusNode(debugLabel: '设置窗口');
  final _bucket = PageStorageBucket();
  final _query = ValueNotifier('');

  @override
  void initState() {
    super.initState();
    _query.value = model.location.query;
    model.addListener(_navigate);
  }

  @override
  void dispose() {
    model.removeListener(_navigate);
    _root.dispose();
    _query.dispose();
    super.dispose();
  }

  /// 侧栏搜索跳转到下一页时不能带着旧浮层和焦点。标题栏返回也走这里。
  void _navigate() {
    _navigation.currentState?.closePane();
    _search.currentState?.close();
    if (model.instance.window.active && _root.canRequestFocus) _root.requestFocus();
    _query.value = model.location.query;
    setState(() {});
    if (model.page == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && model.instance.window.active) _focusSearch();
      });
    }
  }

  void _focusSearch() {
    final nav = _navigation.currentState;
    if (nav != null && !nav.isPaneOpen) {
      nav.openPane();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && model.instance.window.active) _search.currentState?.requestFocus(selectAll: true);
      });
    } else {
      _search.currentState?.requestFocus(selectAll: true);
    }
  }

  KeyEventResult _keys(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return .ignored;
    if (const Shortcut(.keyF, control: true).matches(e) || const Shortcut(.keyE, control: true).matches(e)) {
      _focusSearch();
    } else if (const Shortcut(.arrowLeft, alt: true).matches(e) || e.logicalKey == LogicalKeyboardKey.browserBack) {
      model.back();
    } else if (const Shortcut(.arrowRight, alt: true).matches(e) || e.logicalKey == LogicalKeyboardKey.browserForward) {
      model.forward();
    } else if (e.logicalKey == LogicalKeyboardKey.escape && _search.currentState?.isOpen == true) {
      _search.currentState!.close();
    } else {
      return .ignored;
    }
    return .handled;
  }

  void _open(SettingPage item) {
    if (item == model.page) {
      _navigation.currentState?.closePane();
      _query.value = '';
      _root.requestFocus();
    } else {
      model.open(item);
    }
  }

  Widget _find({bool autofocus = false}) => WinSearchBox<SettingPage>(
    key: _search,
    modelValue: _query,
    autofocus: autofocus,
    placeholder: '查找设置',
    searchLabel: '搜索设置',
    onSelected: _open,
    onSubmitted: model.search,
    suggestions: (query) => [
      for (final p in SettingPage.search(query).take(10))
        SelectOption(value: p, label: p.title, leading: WinIcon(p.icon), trailing: p.group.title),
    ],
  );

  Widget _home() {
    return Scroll(
      key: const PageStorageKey('settings-home'),

      children: [
        Padding(
          padding: const .only(top: 20, bottom: 38, left: 16, right: 16),
          child: Column(
            children: [
              Div(
                semantics: .new(header: true),
                child: const Text('Windows 设置', style: .new(fontWeight: .w300, fontSize: 24, lineHeight: 1.5)),
              ),
              const SizedBox(height: 33),
              SizedBox(width: 336, child: _find(autofocus: true)),
              const SizedBox(height: 45),
              LayoutBuilder(
                builder: (context, box) {
                  final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                  final minWidth = 242 * math.max(1.0, scale * .88);
                  final columns = (box.maxWidth / minWidth).floor().clamp(1, 5);
                  final width = math.min(270.0 * math.max(1.0, scale), box.maxWidth / columns);
                  return SizedBox(
                    width: width * columns,
                    child: Wrap(
                      children: [
                        for (final group in SettingGroup.values)
                          SizedBox(
                            width: width,
                            child: Div(
                              style: .new(minHeight: 104 * math.max(1.0, scale)),
                              child: WinNavigationTile(
                                key: ValueKey(group),
                                title: group.title,
                                description: group.description,
                                icon: WinIcon(group.icon, size: 32),
                                onPressed: () => _open(group.first),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _results() {
    final query = model.location.query;
    final items = SettingPage.search(query);
    final title = items.isEmpty ? '没有找到与“$query”相关的结果。' : '“$query”的搜索结果';
    return Div(
      style: .new(alignment: .topCenter, width: '100%'),
      child: Div(
        style: .new(maxWidth: 880),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
              child: SizedBox(width: 336, child: _find()),
            ),
            Expanded(
              child: Scroll(
                key: PageStorageKey(model.location),
                primary: false,
                builder: (context, viewport) => Padding(padding: const .fromLTRB(12, 12, 12, 36), child: viewport),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                    child: Div(
                      semantics: .new(header: true),
                      child: Text(title, style: .new(fontSize: 23, fontWeight: .w300)),
                    ),
                  ),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('请检查拼写或尝试使用其他关键字。'),
                          const SizedBox(height: 18),
                          WinHyperlink('返回设置主页', onPressed: model.goHome),
                        ],
                      ),
                    ),
                  for (final page in items)
                    WinCommandButton(
                      key: ValueKey(page),
                      onPressed: () => _open(page),
                      semanticLabel: '${page.group.title}，${page.title}',
                      style: const Style(width: '100%', padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                      child: Row(
                        children: [
                          WinIcon(page.icon, size: 21),
                          const SizedBox(width: 19),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(page.title, style: .new(fontSize: 15)),
                                const SizedBox(height: 3),
                                Text(
                                  [page.group.title, ?page.parent?.title].join('  >  '),
                                  style: .new(
                                    fontSize: 12,
                                    color: DesktopSession.of(context).prefs.foreground.withValues(alpha: .72),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sidebar(SettingGroup group) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        WinCommandButton(
          key: const ValueKey('settings-home-link'),
          semanticLabel: '主页',
          style: const Style(width: '100%', minHeight: 48, padding: EdgeInsets.symmetric(horizontal: 16)),
          onPressed: model.goHome,
          child: const Row(
            children: [
              WinIcon(.home),
              SizedBox(width: 16),
              Expanded(child: Text('主页', style: .new(fontSize: 14))),
            ],
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(16, 7, 16, 0), child: _find()),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 23),
          child: Text(group.title, style: .new(fontSize: 14, fontWeight: .w600, lineHeight: 1.5)),
        ),
      ],
    );
  }

  Widget _section(SettingPage page) => WinNavigationView<SettingPage>(
    key: _navigation,
    value: page.parent ?? page,
    onChanged: _open,
    paneWidth: SettingsApp.paneWidth,
    collapseAt: SettingsApp.breakpoint,
    paneHeader: _sidebar(page.group),
    header: LayoutBuilder(
      builder: (context, box) {
        final narrow = box.maxWidth < 390;
        final title = Div(
          semantics: .new(header: true),
          child: Text(
            page.title,
            key: const ValueKey('settings-title'),
            style: .new(
              fontSize: narrow ? 19 : 28,
              lineHeight: narrow ? 1.25 : 1.4,
              fontWeight: .w300,
              maxLines: narrow ? 2 : 1,
              textOverflow: .ellipsis,
            ),
          ),
        );
        return Padding(
          padding: narrow ? const EdgeInsets.fromLTRB(5, 8, 12, 8) : const EdgeInsets.fromLTRB(24, 15, 14, 18),
          child: narrow
              ? MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.5,
                  child: WinTooltip(message: page.title, child: title),
                )
              : title,
        );
      },
    ),
    items: [for (final p in page.group.pages) WinNavigationItem(value: p, icon: WinIcon(p.icon), title: p.title)],
    child: SettingsBody(key: ValueKey(page), model: model, page: page),
  );

  @override
  Widget build(BuildContext context) {
    final prefs = DesktopSession.of(context).prefs;
    return Div(
      style: .new(bgColor: prefs.surface),
      child: Focus(
        focusNode: _root,
        skipTraversal: true,
        autofocus: model.page != null,
        onKeyEvent: _keys,
        child: PageStorage(
          bucket: _bucket,
          child: Div(
            style: .new(fontSize: 14, lineHeight: 1.44, fontWeight: .normal, color: prefs.foreground),
            child: switch (model.location) {
              (page: final page?, query: _) => _section(page),
              (page: null, query: '') => _home(),
              _ => _results(),
            },
          ),
        ),
      ),
    );
  }
}
