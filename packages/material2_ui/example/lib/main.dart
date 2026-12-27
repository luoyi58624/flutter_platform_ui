import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry, kIsWeb;
import 'package:flutter/services.dart' show BrowserContextMenu, FontLoader, TextInputConfiguration, rootBundle;
import 'package:flutter/widgets.dart' hide Icon;
import 'package:material2_ui/material2_ui.dart';

import 'src/catalog.dart';
import 'src/drag_comparison.dart';
import 'src/overview.dart';
import 'src/widgets/demo_code.dart';

Future<void> main() async {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Roboto'], await rootBundle.loadString('assets/roboto/LICENSE.txt'));
  });
  // 由示例宿主选择显示自定义右键菜单，组件库不改动全局浏览器设置。
  if (kIsWeb) {
    WidgetsFlutterBinding.ensureInitialized();
    await Future.wait([BrowserContextMenu.disableContextMenu(), GalleryApp._loadWebFont()]);
  }
  runApp(const GalleryApp());
}

/// 画廊从公开入口使用 Material 2；「更多菜单」还能切到官方 Material 按钮对照。
class GalleryApp extends StatefulWidget {
  const GalleryApp({super.key, this.initialPage, this.initialDark = false, this.initialRtl = false});

  static const _webFamily = 'Gallery SC';
  static const _family = kIsWeb ? 'Roboto' : 'Microsoft YaHei';
  static const _fallback = kIsWeb ? [_webFamily] : null;

  /// CanvasKit 不读取系统中文字体。首帧前加载画廊字集，避免内网首次访问全是缺字框。
  static Future<void> _loadWebFont() async {
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks([_webFamily], await rootBundle.loadString('assets/web/OFL.txt'));
    });
    try {
      final loader = FontLoader(_webFamily)..addFont(rootBundle.load('assets/web/GallerySC.ttf'));
      await loader.load();
    } catch (error) {
      // 部署漏文件不应卡住启动；允许引擎尝试常规字体回退。
      debugPrint('Gallery SC: $error');
    }
  }

  final Exhibit? initialPage;
  final bool initialDark;
  final bool initialRtl;

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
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
    final ink = Color(_dark ? 0xfff7f4ff : 0xff232137);
    final accent = Color(_dark ? 0xffb9a5ff : 0xff5933c5);
    final canvas = Color(_dark ? 0xff17161f : 0xfff6f6fb);
    final surface = Color(_dark ? 0xff252431 : 0xffffffff);
    final colors = <Object, Object>{
      ThemeType.primary: accent,
      Tokens.textColor: ink,
      Tokens.iconColor: ink,
      Tokens.bgColor: canvas,
      Tokens.cardColor: surface,
    };
    return WidgetsApp(
      title: 'Material 2 · 组件画廊',
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: M2Components.localizationsDelegates,
      color: accent,
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: <T>(settings, builder) =>
          PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
      builder: (context, child) => Directionality(
        textDirection: _rtl ? .rtl : .ltr,
        child: ThemeModeProvider(
          data: ThemeModeData(brightness: _dark ? .dark : .light),
          child: ComponentProvider(
            components: const M2Components(),
            style: Style(
              vars: colors,
              onDark: Style(vars: colors),
              fontFamily: GalleryApp._family,
              fontFamilyFallback: GalleryApp._fallback,
            ),
            child: DefaultTextStyle(
              style: TextStyle(
                fontFamily: GalleryApp._family,
                fontFamilyFallback: GalleryApp._fallback,
                fontSize: 14,
                color: ink,
                decoration: TextDecoration.none,
              ),
              child: child!,
            ),
          ),
        ),
      ),
      home: LayoutBuilder(
        builder: (context, constraints) {
          // 开发用的拖拽采样对照独立启动，不打断用户在画廊里的调节。
          if (const bool.fromEnvironment('DRAG_COMPARISON')) return const DragComparisonPage();
          final wide = constraints.maxWidth >= 900;
          final page = _page;
          return M2Scaffold(
            appBar: M2AppBar(
              themeData: M2AppBarThemeData(
                elevation: 1,
                style: Style(bgColor: surface, color: ink, iconColor: ink, height: 64),
              ),
              automaticallyImplyLeading: false,
              leading: wide
                  ? Padding(
                      padding: const EdgeInsetsDirectional.only(start: 14),
                      child: Icon(Icons.layers, color: accent, size: 32),
                    )
                  : M2IconButton(
                      key: const Key('catalog'),
                      icon: Icons.menu,
                      tooltip: '组件目录',
                      onTap: (_) {
                        M2Drawer.show<void>(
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
                    compact ? 'M2' : 'Material 2',
                    semanticsLabel: 'Material 2',
                    textDirection: .ltr,
                    maxLines: 1,
                    style: TextStyle(color: ink, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -.4),
                  );
                },
              ),
              actions: [
                M2IconButton(
                  key: const Key('direction'),
                  icon: _rtl ? Icons.format_textdirection_l_to_r : Icons.format_textdirection_r_to_l,
                  tooltip: _rtl ? '从左到右' : '从右到左',
                  onTap: (_) => setState(() => _rtl = !_rtl),
                ),
                M2IconButton(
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
                if (wide) const M2Divider(vertical: true),
                Expanded(
                  child: Scroll.single(
                    key: ValueKey(page?.id ?? 'home'),
                    padding: .all(wide ? 32 : 16),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: page?.maxWidth ?? 1112),
                        child: page == null
                            ? Overview(open: (id) => _select(Exhibit.named(id)))
                            // 侧栏与演示区各自连续遍历，不能按屏幕纵坐标在两栏之间来回跳。
                            : FocusTraversalGroup(
                                child: Column(
                                  crossAxisAlignment: .stretch,
                                  spacing: 16,
                                  children: [
                                    Align(
                                      alignment: AlignmentDirectional.centerStart,
                                      child: M2Button(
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
                                        Text(page.symbol, style: .new(fontSize: 16, color: accent)),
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
  late final _scroll = ScrollDriver(
    initialPixels: widget.memory?.offset ?? 0,
    onDetach: (position) {
      final memory = widget.memory;
      if (memory == null || !position.hasDimensions) return;
      memory.offset = position.pixels;
      memory.page = widget.selected;
    },
  );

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
      if (!mounted || !_scroll.attached) return;
      final viewport = _scroll.position;
      final top = index * extent;
      if (top >= viewport.pixels && top + extent <= viewport.pixels + viewport.viewportDimension) return;
      final target = top + (extent - viewport.viewportDimension) / 2;
      _scroll.jumpTo(target.clamp(0.0, viewport.maxScrollExtent));
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final active = vars.primary;
    final entries = _matches(_query);
    final extent = (MediaQuery.textScalerOf(context).scale(14) * 1.5 + 24).clamp(46.0, double.infinity);
    final rows = <Widget>[];
    Widget item(Exhibit? entry) {
      final selected = entry == widget.selected;
      if (selected) _showSelection(rows.length, extent);
      final color = selected ? active : vars.textColor.withValues(alpha: .84);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: M2Button(
          key: ValueKey('nav-${entry?.id ?? 'home'}'),
          block: true,
          variant: .text,
          style: Style(
            bgColor: selected ? active.withValues(alpha: .1) : null,
            color: color,
            iconColor: color,
            borderRadius: .circular(6),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            minHeight: 42,
          ),
          onTap: (_) => widget.pick(entry),
          child: Row(
            spacing: 14,
            children: [
              Icon(entry?.icon ?? Icons.grid_view, size: 20, color: color),
              Expanded(
                child: Text(
                  entry?.title ?? '组件总览',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontWeight: selected ? .bold : .normal),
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
            child: Align(
              alignment: AlignmentDirectional.bottomStart,
              child: Text(
                entry.section,
                style: TextStyle(fontSize: 12, fontWeight: .w600, color: vars.textColor.withValues(alpha: .58)),
              ),
            ),
          ),
        );
      }
      rows.add(item(entry));
    }

    return ColoredBox(
      color: vars.cardColor,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
            child: M2Input(
              key: const Key('search'),
              value: _initialText,
              placeholder: '搜索组件',
              inputConfiguration: const TextInputConfiguration(inputAction: .search),
              onSubmitted: _submit,
              prefixIcon: Icons.search,
              clearable: true,
              onChanged: (v) {
                widget.memory?.search = v;
                if (_scroll.attached) _scroll.jumpTo(0);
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
              child: Scroll.virtual(
                key: const Key('gallery-navigation'),
                controller: _scroll,
                segments: [
                  VirtualPadding(
                    padding: const .fromLTRB(12, 0, 12, 20),
                    child: VirtualList.builder(
                      itemExtent: extent,
                      itemCount: rows.length,
                      itemBuilder: (_, i) => rows[i],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
