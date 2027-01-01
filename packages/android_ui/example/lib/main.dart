import 'package:core_widgets/base_widgets.dart' show Scaffold;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show BrowserContextMenu, TextInputConfiguration;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/cores.dart' show Text;
import 'package:android_ui/android_ui.dart';

import 'src/catalog.dart';
import 'src/drag_comparison.dart';
import 'src/overview.dart';
import 'src/widgets/demo_code.dart';

Future<void> main() async {
  // 由示例宿主选择显示自定义右键菜单，组件库不改动全局浏览器设置。
  if (kIsWeb) {
    WidgetsFlutterBinding.ensureInitialized();
    await BrowserContextMenu.disableContextMenu();
  }
  const version = bool.fromEnvironment('M3') ? AndroidVersion.m3 : AndroidVersion.m2;
  Components.instance = const AndroidComponents(version: version);
  runApp(const App(child: GalleryApp(initialVersion: version)));
}

/// 在顶栏切换整个画廊的 Material 版本。导航器、当前页面和表单草稿不会重建。
class GalleryApp extends StatefulWidget {
  const GalleryApp({
    super.key,
    this.initialPage,
    this.initialDark = false,
    this.initialRtl = false,
    this.initialVersion = .m2,
  });

  /// 初始设计版本，默认保留 M2。
  final AndroidVersion initialVersion;
  final Exhibit? initialPage;
  final bool initialDark;
  final bool initialRtl;

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  late AndroidVersion _version = widget.initialVersion;
  late bool _dark = widget.initialDark;
  late bool _rtl = widget.initialRtl;
  late Exhibit? _page = widget.initialPage;
  final _sidebar = _DirectoryMemory();

  void _select(Exhibit? page) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _page = page);
  }

  @override
  Widget build(BuildContext context) {
    final m3 = _version == .m3;
    final target = m3 ? 'M2' : 'M3';
    final name = m3 ? 'Material 3' : 'Material 2';
    // M2 保留原来的画廊配色；M3 直接展示组件包的基准明暗色。
    final ink = Color(_dark ? 0xfff7f4ff : 0xff232137);
    final accent = Color(_dark ? 0xffb9a5ff : 0xff5933c5);
    final canvas = Color(_dark ? 0xff17161f : 0xfff6f6fb);
    final surface = Color(_dark ? 0xff252431 : 0xffffffff);
    final colors = <Object, Object>{
      ThemeType.primary: accent,
      Tokens.text: Style(color: ink, iconColor: ink),
      Tokens.bgColor: canvas,
      Tokens.cardColor: surface,
    };
    return WidgetsApp(
      title: '$name · 组件画廊',
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: AndroidComponents.localizationsDelegates,
      color: m3 ? const .new(0xff6750a4) : accent,
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: <T>(settings, builder) =>
          PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
      builder: (context, child) => Directionality(
        textDirection: _rtl ? .rtl : .ltr,
        child: ThemeModeProvider(
          data: .new(brightness: _dark ? .dark : .light),
          child: Div(
            style: AndroidComponents(version: _version).style.merge(
              .new(
                vars: m3 ? null : colors,
                onDark: m3 ? null : .new(vars: colors),
                direction: _rtl ? .rtl : .ltr,
                fontSize: 14,
                textDecorationLine: .none,
              ),
            ),
            child: child!,
          ),
        ),
      ),
      home: LayoutBuilder(
        builder: (context, constraints) {
          // 开发用的拖拽采样对照独立启动，不打断用户在画廊里的调节。
          if (const bool.fromEnvironment('DRAG_COMPARISON')) return const DragComparisonPage();
          final wide = constraints.maxWidth >= 900;
          final vars = Div.of(context);
          final page = _page;
          return Scaffold(
            appBar: AppBar.buildToolbar(
              style: m3
                  ? null
                  : .new(
                      bgColor: surface,
                      color: ink,
                      iconColor: ink,
                      height: 64,
                      vars: {Tokens.appBar: const AndroidAppBarThemeData(elevation: 1)},
                    ),
              automaticallyImplyLeading: false,
              leading: wide
                  ? Padding(
                      padding: const EdgeInsetsDirectional.only(start: 14),
                      child: Icon(Icons.layers, color: vars.primary, size: 32),
                    )
                  : IconButton(
                      key: const Key('catalog'),
                      icon: Icons.menu,
                      tooltip: '组件目录',
                      onTap: (_) {
                        AndroidDrawer.show<void>(
                          context,
                          placement: _rtl ? .right : .left,
                          child: Builder(
                            builder: (ctx) => SafeArea(
                              child: _Navigation(
                                selected: page,
                                pick: (next) {
                                  Navigator.of(ctx).pop();
                                  _select(next);
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    ),
              title: LayoutBuilder(
                builder: (context, space) {
                  final compact = space.maxWidth < 5.3 * MediaQuery.textScalerOf(context).scale(20);
                  return Text(
                    compact ? _version.name.toUpperCase() : name,
                    semantics: .new(label: name),
                    style: .new(
                      color: vars.textColor,
                      fontSize: m3 ? 22 : 20,
                      fontWeight: m3 ? .w400 : .w700,
                      letterSpacing: m3 ? 0 : -.4,
                      direction: .ltr,
                      maxLines: 1,
                    ),
                  );
                },
              ),
              actions: [
                Button(
                  key: const .new('version'),
                  variant: .outline,
                  type: .primary,
                  semanticLabel: '切换到 $target',
                  style: .new(minWidth: 48, padding: .symmetric(horizontal: wide ? 16 : 8)),
                  onTap: (_) {
                    // 只在画廊切换同一套 Android 实现的外观；页面和导航器保持挂载。
                    setState(() => _version = m3 ? .m2 : .m3);
                    Components.instance = AndroidComponents(version: _version);
                  },
                  child: wide ? '切换到 $target' : target,
                ),
                IconButton(
                  key: const Key('direction'),
                  icon: _rtl ? Icons.format_textdirection_l_to_r : Icons.format_textdirection_r_to_l,
                  tooltip: _rtl ? '从左到右' : '从右到左',
                  onTap: (_) => setState(() => _rtl = !_rtl),
                ),
                IconButton(
                  key: const Key('theme'),
                  icon: _dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  tooltip: _dark ? '切换浅色' : '切换深色',
                  onTap: (_) => setState(() => _dark = !_dark),
                ),
                const SizedBox(width: 8),
              ],
            ),
            body: Row(
              crossAxisAlignment: .stretch,
              children: [
                if (wide)
                  SizedBox(
                    width: 244,
                    child: _Navigation(selected: page, pick: _select, memory: _sidebar),
                  ),
                if (wide) const Divider(vertical: true),
                Expanded(
                  child: Scroll(
                    key: ValueKey(page?.id ?? 'home'),
                    children: [
                      Padding(
                        padding: .all(wide ? 32 : 16),
                        child: Div(
                          style: .new(alignment: .topCenter),
                          child: Div(
                            style: .new(maxWidth: page?.maxWidth ?? 1112),
                            child: page == null
                                ? Overview(open: (id) => _select(Exhibit.named(id)))
                                // 侧栏与演示区各自连续遍历，不能按屏幕纵坐标在两栏之间来回跳。
                                : FocusTraversalGroup(
                                    child: Column(
                                      crossAxisAlignment: .stretch,
                                      spacing: 16,
                                      children: [
                                        Div(
                                          style: .new(alignment: .centerStart),
                                          child: Button(
                                            key: const .new('back'),
                                            // 打开详情后直接进入示例区，不必先遍历整列目录。
                                            autofocus: wide,
                                            variant: .text,
                                            type: .primary,
                                            onTap: (_) => _select(null),
                                            child: const Row(
                                              mainAxisSize: .min,
                                              spacing: 8,
                                              children: [
                                                Icon(Icons.arrow_back),
                                                Div(child: '组件总览'),
                                              ],
                                            ),
                                          ),
                                        ),
                                        Wrap(
                                          spacing: 14,
                                          runSpacing: 6,
                                          crossAxisAlignment: .center,
                                          children: [
                                            Text(page.title, style: const .new(fontSize: 26, fontWeight: .bold)),
                                            Text(page.symbol, style: .new(fontSize: 16, color: vars.primary)),
                                          ],
                                        ),
                                        page.page,
                                        DemoCode(path: page.path, title: page.title),
                                        if (page.extra case final extra?) ...[
                                          extra.page,
                                          DemoCode(path: 'lib/src/examples/${extra.id}.dart', title: extra.title),
                                        ],
                                      ],
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 在桌面侧栏卸载时只保留数据，不让隐藏的列表继续布局或占用焦点。
class _DirectoryMemory {
  String search = '';
  double offset = 0;
  Exhibit? page;
}

class _Navigation extends StatefulWidget {
  const _Navigation({required this.selected, required this.pick, this.memory});
  final _DirectoryMemory? memory;
  final Exhibit? selected;
  final ValueChanged<Exhibit?> pick;
  @override
  State<_Navigation> createState() => _NavigationState();
}

class _NavigationState extends State<_Navigation> {
  late final _initialText = widget.memory?.search ?? '';
  late String _query = _initialText.trim().toLowerCase();
  late bool _reveal = widget.memory == null || widget.memory!.page != widget.selected;
  final _scroll = GlobalKey<ScrollState>();

  @override
  void deactivate() {
    final memory = widget.memory;
    final state = _scroll.currentState;
    if (memory != null && state != null && state.hasDimensions) {
      memory.offset = state.offset;
      memory.page = widget.selected;
    }
    super.deactivate();
  }

  @override
  void didUpdateWidget(_Navigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) _reveal = true;
  }

  List<Exhibit> _matches(String query) =>
      Exhibit.all.where((v) => ('${v.title} ${v.section} ${v.symbol} ${v.id}').toLowerCase().contains(query)).toList();

  /// 只打开唯一命中或精确命中。输入法确认与提交可在同一帧，不能复用上次构建的筛选结果。
  void _submit(String text) {
    final query = text.trim().toLowerCase();
    if (query.isEmpty) return;
    final results = _matches(query);
    final target = results.length == 1
        ? results.first
        : results.where((e) => e.id == query || e.title == query || e.symbol.toLowerCase() == query).firstOrNull;
    if (target != null) widget.pick(target);
  }

  /// 目录采用等高槽位。目标在懒加载范围外也能定位，无需为每个条目持有全局键。
  /// 只响应选页或清空搜索；换主题时保留用户手动浏览的位置。
  void _showSelection(int index, double extent) {
    if (!_reveal || index < 0) return;
    _reveal = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _scroll.currentState == null) return;
      final viewport = _scroll.currentState!;
      final top = index * extent;
      if (top >= viewport.offset && top + extent <= viewport.offset + viewport.viewportDimension) return;
      final target = top + (extent - viewport.viewportDimension) / 2;
      viewport.jumpTo(target.clamp(0.0, viewport.maxScrollExtent));
    });
  }

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final m3 = (Components.instance as AndroidComponents).version == .m3;
    final active = vars.primary;
    final entries = _matches(_query);
    final extent = (MediaQuery.textScalerOf(context).scale(14) * 1.5 + 24).clamp(m3 ? 56.0 : 46.0, double.infinity);
    final rows = <Widget>[];
    Widget item(Exhibit? entry) {
      final selected = entry == widget.selected;
      if (selected) _showSelection(rows.length, extent);
      final color = selected ? active : vars.textColor.withValues(alpha: .84);
      return Padding(
        padding: const .symmetric(vertical: 2),
        child: Button(
          key: ValueKey('nav-${entry?.id ?? 'home'}'),
          block: true,
          variant: .text,
          style: .new(
            bgColor: selected ? active.withValues(alpha: .1) : null,
            color: color,
            iconColor: color,
            borderRadius: .circular(m3 ? extent / 2 : 6),
            padding: const .symmetric(horizontal: 14),
            minHeight: m3 ? 52 : 42,
          ),
          onTap: (_) => widget.pick(entry),
          child: Row(
            spacing: 14,
            children: [
              Icon(entry?.icon ?? Icons.grid_view, size: 20, color: color),
              Expanded(
                child: Text(
                  entry?.title ?? '组件总览',
                  style: .new(
                    color: color,
                    fontWeight: selected ? .bold : .normal,
                    maxLines: 1,
                    textOverflow: .ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_query.isEmpty) rows.add(item(null));
    if (entries.isEmpty) {
      rows.add(const Center(child: Text('没有匹配的组件')));
    }
    for (final (i, entry) in entries.indexed) {
      if (i == 0 || entries[i - 1].section != entry.section) {
        rows.add(
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 0, 8),
            child: Div(
              style: .new(alignment: .bottomStart),
              child: Text(
                entry.section,
                style: .new(fontSize: 12, fontWeight: .w600, color: vars.textColor.withValues(alpha: .58)),
              ),
            ),
          ),
        );
      }
      rows.add(item(entry));
    }

    return Div(
      style: .new(bgColor: vars.cardColor),
      child: Column(
        children: [
          Padding(
            padding: const .fromLTRB(16, 20, 16, 12),
            child: Input(
              key: const Key('search'),
              value: _initialText,
              placeholder: '搜索组件',
              inputConfiguration: const TextInputConfiguration(inputAction: .search),
              onSubmitted: _submit,
              themeData: AndroidInputThemeData(prefixIcon: Icons.search, clearable: true),
              onChanged: (v) {
                widget.memory?.search = v;
                _scroll.currentState?.jumpTo(0);
                setState(() {
                  _query = v.trim().toLowerCase();
                  _reveal = _query.isEmpty;
                });
              },
            ),
          ),
          Expanded(
            // 已滚出视口的缓存行不能按负坐标排在顶栏和搜索框之前。
            child: FocusTraversalGroup(
              child: KeyedSubtree(
                key: const Key('gallery-navigation'),
                child: Scroll(
                  initialPixels: widget.memory?.offset ?? 0,
                  key: _scroll,
                  children: [
                    VirtualList.builder(
                      padding: const .fromLTRB(12, 0, 12, 20),
                      itemExtent: extent,
                      itemCount: rows.length,
                      itemBuilder: (_, i) => rows[i],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
