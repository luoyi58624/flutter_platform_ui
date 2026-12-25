import 'dart:async';

import 'package:base_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, Uint8List;
import 'package:flutter/services.dart'
    show DefaultProcessTextService, MethodChannel, MissingPluginException, PlatformException, SystemChannels;
import 'package:url_launcher/url_launcher.dart' show LaunchMode, launchUrl;

import '../components/overlays/menu_style.dart';
import '../theme/icons.dart';
import 'floating_toolbar/index.dart';

/// 将无品牌选区操作转换为 Material 菜单；不再创建第二个右键触发器或 Overlay。
abstract final class MaterialSelectionMenus {
  /// 右键菜单保留禁用项和快捷键。关闭只影响当前展示。
  static Widget contextMenu(BuildContext context, SelectionMenuState state) => SelectionMenuPositioned(
    state: state,
    builder: (context, placement) => Menu(
      items: items(context, state),
      style: MaterialMenuStyle.resolve(),
      itemStyleBuilder: MaterialMenuStyle.itemStyle,
      backIcon: PlatformIcons.current.back,
      onClose: state.close,
    ),
  );

  /// 浮动菜单只展示可用项，可通过 builder 替换整条工具栏。
  static Widget toolbar(BuildContext context, SelectionMenuState state) => toolbarWith(state);

  /// 复用标准命令、平台扩展与锚点定位，只替换按钮呈现方式。
  static Widget toolbarWith(SelectionMenuState state, {FloatingToolbarBuilder? builder}) =>
      _ToolbarContent(key: ObjectKey(state), state: state, builder: builder);

  /// 获取已本地化的标准命令，适用于自定义菜单。
  static List<MenuItem> items(BuildContext context, SelectionMenuState state) => _items(context, state, const []);

  static List<MenuItem> _items(BuildContext context, SelectionMenuState state, List<_ProcessTextEntry> catalog) {
    final labels =
        Localizations.of<WidgetsLocalizations>(context, WidgetsLocalizations) ?? const DefaultWidgetsLocalizations();
    final toolbar = state.type == .floatingToolbar;
    MenuItem standard(String title, Shortcut shortcut, bool enabled, VoidCallback run) => MenuItem(
      title: title,
      shortcut: toolbar ? null : shortcut,
      disabled: !enabled,
      onPressed: enabled ? run : null,
    );
    final selected = toolbar ? state.selectedText : null;
    final text = selected != null && selected.trim().isNotEmpty ? selected : null;
    final link = text == null ? null : _PlatformActions.webUri(text.trim());
    Future<void> external(Future<void> Function() run) async {
      if (!state.isActive) return;
      state.clearSelection();
      state.close();
      try {
        await run();
      } on MissingPluginException {
        // 桌面或测试宿主可能没有安装平台插件。
      } on PlatformException {
        // 系统拒绝动作时不重复发起，也不回写其它选区。
      }
    }

    return List.unmodifiable([
      if (link != null)
        MenuItem(
          title: link.host,
          onPressed: () => external(() async {
            await launchUrl(link, mode: LaunchMode.externalApplication);
          }),
        ),
      if (toolbar ? state.canCut : state.supportsCut)
        standard(labels.cutButtonLabel, Shortcut.cut, state.canCut, state.cut),
      if (!toolbar || state.canCopy) standard(labels.copyButtonLabel, Shortcut.copy, state.canCopy, state.copy),
      if (text != null &&
          (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS))
        MenuItem(
          title: labels.shareButtonLabel,
          onPressed: () => external(() => SystemChannels.platform.invokeMethod<void>('Share.invoke', text)),
        ),
      if (toolbar ? state.canPaste : state.supportsPaste)
        standard(labels.pasteButtonLabel, Shortcut.paste, state.canPaste, state.paste),
      if (!toolbar || state.canSelectAll)
        standard(labels.selectAllButtonLabel, Shortcut.selectAll, state.canSelectAll, state.selectAll),
      if (text != null && link == null)
        for (final entry in catalog)
          MenuItem(
            title: entry.label,
            leading: entry.icon == null ? null : Image.memory(entry.icon!, width: 20, height: 20),
            onPressed: () async {
              if (!state.isActive) return;
              try {
                final value = await _PlatformActions.service.processTextAction(entry.id, text, !state.canReplace);
                if (value != null && state.isActive && state.canReplace) state.replace(value);
              } on PlatformException {
                // 用户取消或处理器已被移除。
              } on MissingPluginException {
                // 宿主未安装处理器。
              } finally {
                state.close();
              }
            },
          ),
    ]);
  }
}

class _ToolbarContent extends StatefulWidget {
  const _ToolbarContent({super.key, required this.state, this.builder});
  final SelectionMenuState state;
  final FloatingToolbarBuilder? builder;

  @override
  State<_ToolbarContent> createState() => _ToolbarContentState();
}

/// 每轮最多查询一次。超时后固定本轮布局，异步返回不得操作后续选区。
class _ToolbarContentState extends State<_ToolbarContent> {
  // 同一个浮层只查询一次。迟到的系统动作仅在下次打开时参与布局。
  static final _catalogs = Expando<Future<List<_ProcessTextEntry>>>();
  Timer? _deadline;
  List<_ProcessTextEntry>? _catalog;
  List<MenuItem>? _shown;

  @override
  void initState() {
    super.initState();
    final text = widget.state.selectedText?.trim();
    if (defaultTargetPlatform != TargetPlatform.android ||
        text == null ||
        text.isEmpty ||
        _PlatformActions.webUri(text) != null) {
      _catalog = const [];
      return;
    }
    final owner = Overlay.maybeOf(context, rootOverlay: true) ?? context;
    final pending = _catalogs[owner] ??= _PlatformActions.loadActions();
    _deadline = Timer(const Duration(milliseconds: 300), () {
      if (mounted && widget.state.isActive) setState(() => _catalog = const []);
    });
    pending.then((result) {
      _deadline?.cancel();
      if (mounted && widget.state.isActive && _catalog == null) setState(() => _catalog = result);
    });
  }

  @override
  void dispose() {
    _deadline?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = _catalog;
    if (catalog == null) return const SizedBox.shrink();
    if (widget.state.isActive) _shown = MaterialSelectionMenus._items(context, widget.state, catalog);
    final items = _shown;
    if (items == null || items.isEmpty) return const SizedBox.shrink();
    return SelectionMenuPositioned(
      state: widget.state,
      builder: (context, placement) =>
          widget.builder?.call(context, items, isAbove: placement.isAbove) ??
          FloatingToolbar(items: items, isAbove: placement.isAbove),
    );
  }
}

typedef _ProcessTextEntry = ({String id, String label, Uint8List? icon});

/// 与平台的文本处理器、图标通道和外部链接打交道。失败时保留标准命令。
abstract final class _PlatformActions {
  static final service = DefaultProcessTextService();
  static const _channel = MethodChannel('el/android_process_text_icons');
  static Future<Map<String, Uint8List>> _queryProcessTextIcons(List<String> ids) async {
    try {
      return await _channel.invokeMapMethod<String, Uint8List>('queryIcons', ids) ?? const {};
    } on MissingPluginException {
      return const {};
    } on PlatformException {
      return const {};
    }
  }

  static Future<List<_ProcessTextEntry>> loadActions() async {
    try {
      final actions = await service.queryTextActions();
      final icons = actions.isEmpty
          ? const <String, Uint8List>{}
          : await _queryProcessTextIcons([for (final a in actions) a.id]);
      return [for (final a in actions) (id: a.id, label: a.label, icon: icons[a.id])];
    } on PlatformException {
      return [];
    } on MissingPluginException {
      return [];
    }
  }

  static Uri? webUri(String text) {
    if (RegExp(r'\s').hasMatch(text)) return null;
    final uri = Uri.tryParse(text.toLowerCase().startsWith('www.') ? 'https://$text' : text);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      return null;
    }
    return uri;
  }
}
