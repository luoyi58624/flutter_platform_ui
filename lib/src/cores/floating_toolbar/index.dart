import 'dart:math' as math;

import 'package:flutter/painting.dart' as flutter show BoxShadow, TextPainter;
import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent, LogicalKeyboardKey;

import 'package:base_ui/base_ui.dart';

/// 构建移动端选区工具条的内容。通过 [ElComponents.floatingToolbarBuilder] 替换。
///
/// 选区宿主负责显示、定位和关闭浮层，构建器只需返回工具条，不必创建 Overlay。
/// `items` 已包含本地化标题和选区命令。自定义按钮时，若 [ElMenuItem.disabled]
/// 为 true 或 [ElMenuItem.onPressed] 为空，应禁用按钮；否则点击时调用该回调。
///
/// `isAbove` 是宿主的定位结果，不是定位指令。复用默认工具条时请原样传递：
/// ```dart
/// @override
/// ElFloatingToolbarBuilder get floatingToolbarBuilder =>
///     (context, items, {required isAbove}) =>
///         ElFloatingToolbar(items: items, isAbove: isAbove);
/// ```
typedef ElFloatingToolbarBuilder = Widget Function(
  BuildContext context,
  List<ElMenuItem> items, {
  required bool isAbove,
});

/// 移动端选区工具条。选区宿主决定何时显示，放不下的命令收入更多菜单。
class ElFloatingToolbar extends StatefulWidget {
  const ElFloatingToolbar({super.key, required this.items, this.isAbove = true});

  /// 按展示顺序排列的选区命令。
  final List<ElMenuItem> items;

  /// 工具条是否位于选区上方。此值不移动工具条本身。
  ///
  /// 为 true 时更多菜单优先向上展开，为 false 时优先向下展开，以免遮住选区。
  /// 首选方向空间不足时，菜单可改向另一侧展开。
  final bool isAbove;

  @override
  State<ElFloatingToolbar> createState() => _ElFloatingToolbarState();
}

/// 控制选区工具条的更多操作面板。
class _ElFloatingToolbarState extends State<ElFloatingToolbar> {
  static const _label = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);
  static const _shadow = Style(
    borderRadius: BorderRadius.all(Radius.circular(10)),
    boxShadow: [flutter.BoxShadow(color: Color(0x33000000), offset: Offset(0, 6), blurRadius: 20, spreadRadius: -2)],
  );
  static const _row = 42.0;
  static const _moreWidth = 44.0;

  final _more = GlobalKey<_OverflowState>();

  @override
  Widget build(BuildContext context) => widget.items.isEmpty ? const Div() : LayoutBuilder(builder: _buildBar);

  /// 按可用宽度排列命令，空间不足时为更多按钮预留位置。
  Widget _buildBar(BuildContext context, BoxConstraints constraints) {
    final items = widget.items;
    final widths = _measure(context, items);
    final limit = constraints.maxWidth;
    var count = items.length;
    if (widths.fold<double>(0, (a, b) => a + b) > limit) {
      var room = limit - _moreWidth;
      count = 0;
      while (count < widths.length && widths[count] <= room) {
        room -= widths[count++];
      }
    }
    final dark = MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark;
    final ink = dark ? const Color(0xffe8eaed) : const Color(0xff222222);
    final surface = Style(
      userSelect: .none,
      color: ink,
      iconColor: ink,
      iconSize: 20,
      fontSize: 14,
      fontWeight: .w600,
      bgColor: dark ? const Color(0xe82c2c2c) : const Color(0xeafdfdfd),
      clipBehavior: .antiAlias,
      borderRadius: _shadow.borderRadius,
      backdropFilter: const Filter(blur: 13),
    );
    // 阴影绘制在背景模糊的裁剪范围外。
    Widget panel(Widget child) => Div(
      style: _shadow,
      child: Div(style: surface, child: child),
    );

    Widget action(
      ElMenuItem item,
      double width, {
      bool inList = false,
      bool more = false,
      double top = 0,
      double bottom = 0,
    }) {
      if (item.isDivider) {
        return Div(
          style: Style(
            width: inList ? width : 1,
            height: inList ? 1 + top + bottom : 20,
            bgColor: ink.withValues(alpha: .18),
          ),
        );
      }
      final run = item.disabled ? null : item.onPressed;
      void invoke() {
        if (run == null) return;
        final overflow = _more.currentState;
        if (overflow != null && overflow.isOpen) {
          overflow.hide();
          if (inList) run();
        } else if (!inList) {
          run();
        }
      }

      return ElTouchAction(
        enabled: run != null,
        child: Div(
          style: Style(
            width: width,
            height: _row + top + bottom,
            borderRadius: more ? BorderRadius.circular(_row / 2) : null,
            alignment: inList ? AlignmentDirectional.centerStart : Alignment.center,
            padding: more ? EdgeInsets.zero : EdgeInsets.fromLTRB(12, top, 12, bottom),
            opacity: run == null ? .36 : 1,
            onHover: run == null ? null : Style(bgColor: ink.withValues(alpha: dark ? .08 : .06)),
            onTap: run == null ? null : Style(bgColor: ink.withValues(alpha: dark ? .14 : .1)),
          ),
          event: run == null
              ? null
              : Event(
                  config: const EventConfig(delayTouchUp: Duration.zero),
                  onTap: (_) => invoke(),
                ),
          semantics: Semantics(
            container: true,
            mergeDescendants: true,
            button: true,
            enabled: run != null,
            label: more ? item.title as String : null,
            onTap: run == null ? null : invoke,
          ),
          child: more
              ? CustomPaint(
                  key: const ValueKey('floating-toolbar-more'),
                  size: const Size.square(18),
                  painter: _MoreDots(ink),
                )
              : Row(
                  mainAxisSize: .min,
                  spacing: 8,
                  children: [
                    for (final part in _parts(item))
                      if (part is String)
                        Flexible(child: ElText(part, maxLines: 1, overflow: .ellipsis))
                      else
                        Div(style: const Style(width: 20, height: 20), child: part),
                  ],
                ),
        ),
      );
    }

    if (count < items.length && Overlay.maybeOf(context) == null) {
      return panel(
        Div(
          style: const Style(height: _row),
          child: ElScroll.sliver(
            primary: false,
            scrollDirection: .horizontal,
            slivers: [
              ElSliverList(children: [for (var i = 0; i < items.length; i++) action(items[i], widths[i])]),
            ],
          ),
        ),
      );
    }
    final buttons = [for (var i = 0; i < count; i++) action(items[i], widths[i])];
    if (count == items.length) {
      return panel(
        ElTouchActionScope(
          child: Row(mainAxisSize: .min, children: buttons),
        ),
      );
    }

    final moreWidth = math.min(limit, _moreWidth);
    final rest = items.skip(count).toList(growable: false);
    final zh = Localizations.maybeLocaleOf(context)?.languageCode == 'zh';
    return _Overflow(
      key: _more,
      enabled: items.any((item) => !item.disabled && item.onPressed != null),
      isAbove: widget.isAbove,
      moreWidth: moreWidth,
      width: widths.skip(count).reduce(math.max).clamp(156.0, 210.0),
      height: rest.fold<double>(8, (height, item) => height + (item.isDivider ? 1 : _row)),
      surface: panel,
      row: (open) => ElTouchActionScope(
        child: Row(
          mainAxisSize: .min,
          children: [
            ...buttons,
            action(
              ElMenuItem(
                title: zh ? (open ? '收起更多操作' : '更多操作') : (open ? 'Hide more actions' : 'More actions'),
                onPressed: () => _more.currentState?.show(),
              ),
              moreWidth,
              more: true,
            ),
          ],
        ),
      ),
      actions: (width) => [
        for (final (i, item) in rest.indexed)
          action(item, width, inList: true, top: i == 0 ? 4 : 0, bottom: i == rest.length - 1 ? 4 : 0),
      ],
    );
  }

  /// 按主栏的文字、图标与间距测量每项宽度。
  static List<double> _measure(BuildContext context, List<ElMenuItem> items) {
    final painter = flutter.TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
      maxLines: 1,
    );
    try {
      return items.map((item) {
        if (item.isDivider) return 1.0;
        final parts = _parts(item);
        painter.text = TextSpan(text: parts.whereType<String>().join(), style: _label);
        painter.layout();
        return 24.0 +
            painter.width.ceilToDouble() +
            20 * parts.where((part) => part is! String).length +
            math.max(0, parts.length - 1) * 8;
      }).toList();
    } finally {
      painter.dispose();
    }
  }

  static List<Object> _parts(ElMenuItem item) => [?item.leading, ?item.title, ?item.shortcut?.label, ?item.trailing];
}

class const _MoreDots(final Color color) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final y in const [5.0, 9.0, 13.0]) {
      canvas.drawCircle(Offset(9, y), 1.15, paint);
    }
  }

  @override
  bool shouldRepaint(_MoreDots old) => old.color != color;
}

/// 更多面板在自己的浮层内处理点击和滚动。主栏只提供尺寸、外观与操作项。
class const _Overflow({
  required super.key,
  required final bool isAbove,
  required final bool enabled,
  required final double moreWidth,
  required final double width,
  required final double height,
  required final Widget Function(Widget) surface,
  required final Widget Function(bool open) row,
  required final List<Widget> Function(double width) actions,
}) extends StatefulWidget {
  @override
  State<_Overflow> createState() => _OverflowState();
}

const _barScale = .9;

class _OverflowState extends State<_Overflow> with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  final _anchor = GlobalKey();
  final _scroll = ScrollController(keepScrollOffset: false);
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 190),
    reverseDuration: const Duration(milliseconds: 180),
  );
  late final _progress = CurvedAnimation(
    parent: _motion,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInOutSine,
  );
  bool _expanded = false;
  bool get isOpen => _expanded && widget.enabled;

  KeyEventResult _escape(KeyEvent event) {
    if (!isOpen || event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    hide();
    return KeyEventResult.handled;
  }

  // 独立使用时可能没有焦点树，不为面板抢焦点。
  bool _withoutFocus(KeyEvent event) =>
      FocusManager.instance.primaryFocus == null && _escape(event) == KeyEventResult.handled;

  void _unsubscribe() {
    FocusManager.instance.removeEarlyKeyEventHandler(_escape);
    HardwareKeyboard.instance.removeHandler(_withoutFocus);
  }

  void show() {
    if (_expanded || !widget.enabled) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _expanded = true);
    FocusManager.instance.addEarlyKeyEventHandler(_escape);
    HardwareKeyboard.instance.addHandler(_withoutFocus);
    _portal.show();
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) {
      _motion.value = 1;
    } else {
      _motion.forward();
    }
  }

  void hide() {
    if (!_expanded) return;
    _unsubscribe();
    setState(() => _expanded = false);
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) {
      _motion.value = 0;
      _portal.hide();
    } else {
      _motion.reverse().then((_) {
        if (mounted && !_expanded && _portal.isShowing) _portal.hide();
      });
    }
  }

  @override
  void didUpdateWidget(_Overflow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_expanded && !widget.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.enabled) hide();
      });
    }
  }

  @override
  void dispose() {
    if (_expanded) _unsubscribe();
    _progress.dispose();
    _motion.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !isOpen,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) hide();
    },
    child: OverlayPortal(
      controller: _portal,
      overlayLocation: OverlayChildLocation.rootOverlay,
      overlayChildBuilder: _panel,
      child: CompositedTransformTarget(
        key: _anchor,
        link: _link,
        child: ScaleTransition(
          scale: _progress.drive(Tween(begin: 1.0, end: _barScale)),
          child: KeyedSubtree(
            key: const ValueKey('floating-toolbar-bar'),
            // 只淡化按钮，保留主栏的背景模糊。
            child: widget.surface(
              FadeTransition(opacity: _progress.drive(Tween(begin: 1.0, end: .65)), child: widget.row(isOpen)),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _panel(BuildContext context) {
    final group = this.context.findAncestorWidgetOfExactType<TapRegion>()?.groupId;
    final overlay = Overlay.of(context, rootOverlay: true);
    final media = MediaQuery.maybeOf(overlay.context) ?? const MediaQueryData();
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return LayoutBuilder(
      builder: (context, constraints) {
        final box = overlay.context.findRenderObject();
        final anchor = _anchor.currentContext?.findRenderObject();
        final safe = ElPopupGeometry.viewport(constraints.biggest, media).deflate(8);
        if (safe.isEmpty || box is! RenderBox || anchor is! RenderBox || !anchor.hasSize) return const Div();

        // 主栏的外壳不参加缩放。中途反向也沿用原始的三点中心和最终边界。
        final transform = anchor.getTransformTo(box);
        final inverse = Matrix4.tryInvert(transform);
        if (inverse == null) return const Div();
        final bounds = MatrixUtils.transformRect(transform, Offset.zero & anchor.size);
        final bar = Rect.fromCenter(
          center: bounds.center,
          width: bounds.width * _barScale,
          height: bounds.height * _barScale,
        );
        final x = rtl ? widget.moreWidth / 2 : anchor.size.width - widget.moreWidth / 2;
        final more = MatrixUtils.transformPoint(transform, Offset(x, anchor.size.height / 2));
        final width = math.min(widget.width, safe.width), height = math.min(widget.height, safe.height);
        final left = (rtl ? bar.left : bar.right - width)
            .clamp(safe.left, math.max(safe.left, safe.right - width))
            .toDouble();
        final bottom = (bar.top + bar.height * .8).clamp(safe.top, safe.bottom);
        final start = (bar.bottom - bar.height * .8).clamp(safe.top, safe.bottom);
        final up = bottom - safe.top, down = safe.bottom - start;
        final above = widget.isAbove ? up >= widget.height || up >= down : down < widget.height && up > down;
        final top = (above ? bottom - height : start)
            .clamp(safe.top, math.max(safe.top, safe.bottom - height))
            .toDouble();
        final pivot = Alignment(
          2 * ((more.dx - left) / width).clamp(0.0, 1.0) - 1,
          2 * ((more.dy - top) / height).clamp(0.0, 1.0) - 1,
        );

        final list = ElTouchActionScope(
          scrollController: _scroll,
          child: ElScroll(controller: _scroll, primary: false, children: widget.actions(width)),
        );
        final panel = widget.surface(
          height == widget.height
              ? list
              : CustomPaint(
                  foregroundPainter: _Thumb(_scroll, media.platformBrightness == Brightness.dark, rtl),
                  child: list,
                ),
        );
        return Div(
          style: Style(pointerEvents: isOpen ? .auto : .none, userSelect: .none),
          child: ExcludeFocus(
            child: ExcludeSemantics(
              excluding: !isOpen,
              child: TapRegion(
                groupId: group,
                child: Stack(
                  children: [
                    // 弹层外的第一次点击只收回本层，不能落到主栏或下面的正文。
                    Positioned.fill(
                      child: Div(
                        event: Event(
                          config: const EventConfig(delayTouchUp: Duration.zero),
                          onTap: (_) => hide(),
                        ),
                      ),
                    ),
                    Positioned(
                      left: left,
                      top: top,
                      width: width,
                      height: height,
                      child: CompositedTransformFollower(
                        link: _link,
                        showWhenUnlinked: false,
                        offset: MatrixUtils.transformPoint(inverse, Offset(left, top)),
                        child: FadeTransition(
                          opacity: _motion.drive(CurveTween(curve: const Interval(0, .7, curve: Curves.easeOut))),
                          child: ScaleTransition(
                            alignment: pivot,
                            scale: _progress.drive(Tween(begin: .18, end: 1.0)),
                            child: KeyedSubtree(key: const ValueKey('floating-toolbar-overflow'), child: panel),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Thumb extends CustomPainter {
  _Thumb(this.scroll, this.dark, this.rtl) : super(repaint: scroll);
  final ScrollController scroll;
  final bool dark, rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (scroll.positions.length != 1 || !scroll.position.hasContentDimensions) return;
    final max = scroll.position.maxScrollExtent;
    if (max <= 0) return;
    final h = size.height * size.height / (size.height + max);
    final y = (size.height - h) * (scroll.offset / max).clamp(0, 1);
    final rect = Rect.fromLTWH(rtl ? 2 : size.width - 5, y, 3, h);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(2)),
      Paint()..color = dark ? const Color(0x66ffffff) : const Color(0x66000000),
    );
  }

  @override
  bool shouldRepaint(_Thumb old) => scroll != old.scroll || dark != old.dark || rtl != old.rtl;
}
