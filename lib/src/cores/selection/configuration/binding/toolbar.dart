import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode, launchUrl;

import '../../../div/style/style.dart' show ElTransition;
import 'process_text_action.dart';
import '../index.dart' show ElSelectionBehavior;
import 'transition.dart';

/// 选区工具条与文字、可用区域边缘之间的统一间距。
const double selectionToolbarGap = 6;
const selectionToolbarExitDuration = Duration(milliseconds: 110);
const _processTextWaitLimit = Duration(milliseconds: 300);

typedef _ProcessTextEntry = ({String id, String label, Uint8List? icon});

/// 工具条打开时的文字与宿主提供的动作。
typedef SelectionToolbarContent = ({String text, VoidCallback dismiss, ValueChanged<String>? replace});

/// 打开选中链接的动作标识，保留调用方提供的显示文案。
class OpenLinkMenuItem extends ContextMenuButtonItem {
  /// 创建由上层提供文案的打开链接动作。
  const OpenLinkMenuItem({required super.onPressed, super.label});
}

bool animateSelectionToolbar(ElSelectionBehavior behavior, [ElTransition? transition]) {
  if (kIsWeb) return false;
  if (transition != null) return transition.totalDuration > Duration.zero;
  return behavior.toolbarDuration > Duration.zero || behavior.toolbarExitDuration > Duration.zero;
}

/// 共用工具条方向、空值和焦点处理，坐标映射由定位宿主提供。
class SelectionToolbar extends StatefulWidget {
  /// positionBuilder 测量和放置 child，再回报真实的上下方向。
  const SelectionToolbar({
    super.key,
    required this.behavior,
    required this.items,
    required this.positionBuilder,
    this.visible = true,
    this.content,
    this.transition,
  });

  const SelectionToolbar.hidden({super.key, required this.behavior, this.transition})
    : items = const [],
      positionBuilder = null,
      visible = false,
      content = null;

  /// 当前选区外观。
  final ElSelectionBehavior behavior;

  /// 宿主准备的动作，工具条只转发回调。
  final List<ContextMenuButtonItem> items;

  /// 用相同坐标系的选区几何放置工具条。
  final Widget Function(BuildContext context, Widget child, ValueChanged<bool> onSideChanged)? positionBuilder;

  final bool visible;
  final SelectionToolbarContent? content;
  final ElTransition? transition;

  @override
  State<SelectionToolbar> createState() => _SelectionToolbarState();
}

class _SelectionToolbarState extends State<SelectionToolbar> with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 195),
    reverseDuration: selectionToolbarExitDuration,
  )..addStatusListener(_animationChanged);
  late final _progress = CurvedAnimation(
    parent: _animation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  SelectionToolbar? _displayed;
  bool _isAbove = true;
  bool _queried = false;
  bool _openingShown = false;
  Timer? _catalogDeadline;
  List<_ProcessTextEntry>? _catalog;
  List<_ProcessTextEntry> _displayedCatalog = const [];
  final _processText = DefaultProcessTextService();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncVisibility();
  }

  @override
  void didUpdateWidget(SelectionToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncVisibility();
  }

  void _syncVisibility() {
    _animation.duration = widget.behavior.toolbarDuration;
    _animation.reverseDuration = widget.behavior.toolbarExitDuration;
    // 先确认外观存在，再启动平台查询和时序，null 不能留下不可见的后台行为。
    if (widget.visible && widget.behavior.buildToolbar(context, widget.items, isAbove: _isAbove) == null) {
      _catalogDeadline?.cancel();
      _catalogDeadline = null;
      _displayed = null;
      _openingShown = false;
      _animation.stop();
      _animation.value = 0;
      return;
    }
    final text = widget.visible && !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? widget.content?.text.trim()
        : null;
    final needsCatalog = text != null && text.isNotEmpty && _webUri(text) == null;
    if (needsCatalog && !_queried) {
      _queried = true;
      unawaited(_queryActions());
    }
    if (needsCatalog && !_openingShown && _catalog == null) {
      _catalogDeadline ??= Timer(_processTextWaitLimit, () {
        if (!mounted || !widget.visible) return;
        // 通道迟迟不返回时，先让常规操作可用。查询仍可为以后打开提供完整结果。
        setState(() {
          _catalog ??= const [];
          _syncVisibility();
        });
      });
      return;
    }
    _catalogDeadline?.cancel();
    _catalogDeadline = null;
    final transition = widget.transition;
    if (widget.visible) {
      if (!_openingShown) {
        _openingShown = true;
        // 同一轮展示和退场复用这份列表。标签和图标都就绪后再参与首帧排版。
        _displayedCatalog = _catalog ?? const [];
      }
      _displayed = widget;
      if (!animateSelectionToolbar(widget.behavior, transition)) {
        if (!_animation.isCompleted) _animation.value = 1;
      } else if (!_animation.isForwardOrCompleted) {
        if (transition == null) {
          _animation.forward();
        } else {
          transition.animateVisibility(_animation, visible: true);
        }
      }
      return;
    }
    _openingShown = false;
    final displayed = _displayed;
    if (displayed == null) return;
    if (animateSelectionToolbar(displayed.behavior, transition) && !_animation.isDismissed) {
      if (_animation.status != AnimationStatus.reverse) {
        if (transition == null) {
          _animation.reverse();
        } else {
          transition.animateVisibility(_animation, visible: false);
        }
      }
    } else {
      _displayed = null;
      _animation.value = 0;
    }
  }

  Future<void> _queryActions() async {
    final actions = await _processText.queryTextActions();
    if (!mounted) return;
    final icons = actions.isEmpty
        ? const <String, Uint8List>{}
        : await queryProcessTextIcons([for (final action in actions) action.id]);
    if (!mounted) return;
    _catalog = [for (final action in actions) (id: action.id, label: action.label, icon: icons[action.id])];
    if (_catalogDeadline != null) setState(_syncVisibility);
  }

  void _animationChanged(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !_openingShown && _displayed != null) {
      setState(() => _displayed = null);
    }
  }

  @override
  void dispose() {
    _catalogDeadline?.cancel();
    _progress.dispose();
    _animation.dispose();
    super.dispose();
  }

  void _updateSide(bool value) {
    if (_isAbove == value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isAbove != value) setState(() => _isAbove = value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final displayed = _displayed;
    if (displayed == null) return const SizedBox.shrink();
    final visible = widget.visible && _openingShown;
    final items = _items(displayed);
    final child = displayed.behavior.buildToolbar(
      context,
      visible
          ? items
          : [
              for (final item in items)
                item is ProcessTextMenuItem
                    ? ProcessTextMenuItem(label: item.label, icon: item.icon, onPressed: null)
                    : item is OpenLinkMenuItem
                    ? OpenLinkMenuItem(label: item.label, onPressed: null)
                    : ContextMenuButtonItem(kind: item.kind, label: item.label, onPressed: null),
            ],
      isAbove: _isAbove,
    );
    if (child == null) return const SizedBox.shrink();
    final transition = widget.transition;
    if (!animateSelectionToolbar(displayed.behavior, transition)) {
      return visible
          ? displayed.positionBuilder!(context, ExcludeFocus(child: child), _updateSide)
          : const SizedBox.shrink();
    }
    final progress = transition == null ? _progress : _animation;
    return displayed.positionBuilder!(
      context,
      ExcludeFocus(
        child: IgnorePointer(
          ignoring: !visible,
          child: ExcludeSemantics(
            excluding: !visible,
            child: FadeTransition(
              opacity: transition == null
                  ? _animation.drive(CurveTween(curve: const Interval(0, .76, curve: Curves.easeOut)))
                  : _animation,
              child: SlideTransition(
                position: Tween(begin: Offset(0, _isAbove ? .23 : -.23), end: Offset.zero).animate(progress),
                child: ScaleTransition(
                  alignment: _isAbove ? Alignment.bottomCenter : Alignment.topCenter,
                  scale: Tween(begin: .79, end: 1.0).animate(progress),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
      _updateSide,
    );
  }

  List<ContextMenuButtonItem> _items(SelectionToolbar toolbar) {
    final content = toolbar.content;
    if (content == null || content.text.trim().isEmpty) return toolbar.items;
    final link = _webUri(content.text.trim());
    final share =
        !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
    final items = toolbar.items;
    return [
      if (link != null)
        OpenLinkMenuItem(
          label: link.host,
          onPressed: () {
            content.dismiss();
            launchUrl(link, mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
          },
        ),
      ...items.where((item) => item.type == .cut || item.type == .copy),
      if (share)
        ContextMenuButtonItem(
          type: .share,
          onPressed: () {
            content.dismiss();
            SystemChannels.platform.invokeMethod<void>('Share.invoke', content.text);
          },
        ),
      ...items.where((item) => item.type != .cut && item.type != .copy),
      if (link == null)
        for (final action in _displayedCatalog)
          ProcessTextMenuItem(
            label: action.label,
            icon: action.icon,
            onPressed: () async {
              content.dismiss();
              final result = await _processText.processTextAction(action.id, content.text, content.replace == null);
              if (result != null) content.replace?.call(result);
            },
          ),
    ];
  }
}

Uri? _webUri(String text) {
  if (RegExp(r'\s').hasMatch(text)) return null;
  final uri = Uri.tryParse(text.toLowerCase().startsWith('www.') ? 'https://$text' : text);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri;
}

/// 选区两端均不可见时，将锚点放到仍可见的正文视口边缘。
Rect selectionToolbarEdgeAnchor(Rect viewport, AxisDirection edge) =>
    Rect.fromCenter(center: edge == AxisDirection.up ? viewport.topCenter : viewport.bottomCenter, width: 0, height: 0);

/// 按同一坐标系计算位置；viewport 已排除安全区和键盘，本函数再保留统一边距。
({Offset offset, bool isAbove}) selectionToolbarPlacement({
  required Rect anchor,
  required Rect viewport,
  required Size childSize,
  required double handleHeight,
}) {
  final left = viewport.left + selectionToolbarGap;
  final right = math.max(left, viewport.right - selectionToolbarGap - childSize.width);
  final top = viewport.top + selectionToolbarGap;
  final bottom = math.max(top, viewport.bottom - selectionToolbarGap - childSize.height);
  final above = anchor.top - selectionToolbarGap - childSize.height;
  final isAbove = above >= top;
  return (
    offset: Offset(
      (anchor.center.dx - childSize.width / 2).clamp(left, right),
      (isAbove ? above : anchor.bottom + handleHeight + selectionToolbarGap).clamp(top, bottom),
    ),
    isAbove: isAbove,
  );
}
