import 'dart:math' as math;

import 'package:flutter/painting.dart' as flutter show TextPainter, TextStyle;
import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent, LogicalKeyboardKey;

import 'package:base_ui/base_ui.dart';

import '../menu/appearance/shared.dart' show MobileActionStyle;

/// 构建移动端选区工具条的内容。通过 [Components.floatingToolbarBuilder] 替换。
///
/// 选区宿主负责显示、定位和关闭浮层，构建器只需返回工具条，不必创建 Overlay。
/// `items` 已包含本地化标题和选区命令。自定义按钮时，若 [MenuItem.disabled]
/// 为 true 或 [MenuItem.onPressed] 为空，应禁用按钮；否则点击时调用该回调。
///
/// `isAbove` 是宿主的定位结果，不是定位指令。复用默认工具条时请原样传递：
/// ```dart
/// @override
/// FloatingToolbarBuilder get floatingToolbarBuilder =>
///     (context, items, {required isAbove}) =>
///         FloatingToolbar(items: items, isAbove: isAbove);
/// ```
typedef FloatingToolbarBuilder = Widget Function(BuildContext context, List<MenuItem> items, {required bool isAbove});

/// 更多面板与主栏如何交接触屏操作。
enum FloatingToolbarInteraction {
  /// 主栏缩小，更多面板覆盖尾侧，支持按住滑选，外部首次点击仅关闭面板。
  touch,

  /// 主栏保持原位，面板锚定三点，使用普通点击，外部点击可继续落到正文。
  anchored,
}

/// 移动端选区工具条。选区宿主决定何时显示，放不下的命令使用触屏 [Menu]，
/// 展开时保留主栏和当前选区焦点。
class FloatingToolbar extends StatefulWidget {
  const FloatingToolbar({
    super.key,
    required this.items,
    this.isAbove = true,
    this.style,
    this.actionStyle,
    this.overflowStyle,
    this.interaction = .touch,
  });

  /// 按展示顺序排列的选区命令。
  final List<MenuItem> items;

  /// 工具条是否位于选区上方。此值不移动工具条本身。
  ///
  /// 为 true 时更多菜单优先向上展开，为 false 时优先向下展开，以免遮住选区。
  /// 首选方向空间不足时，菜单可改向另一侧展开。
  final bool isAbove;

  /// 主栏颜色、圆角、模糊与投影；单行操作高度固定为 42。
  final Style? style;

  /// 按钮外观和文字样式。文字测量与实际绘制使用同一份解析结果。
  final Style? actionStyle;

  /// 更多菜单的外观，未指定时沿用基础移动菜单，不继承普通命令菜单的品牌行装饰。
  final MenuStyle? overflowStyle;

  /// 默认为触屏滑选模式；品牌组件可为 iOS、Web 选择普通锚点模式。
  final FloatingToolbarInteraction interaction;

  @override
  State<FloatingToolbar> createState() => _FloatingToolbarState();
}

/// 控制选区工具条的更多操作面板。
class _FloatingToolbarState extends State<FloatingToolbar> {
  static const _label = flutter.TextStyle(fontSize: MobileActionStyle.fontSize, fontWeight: MobileActionStyle.weight);
  static const _row = MobileActionStyle.rowHeight;
  static const _moreWidth = 44.0;

  final _more = GlobalKey<_OverflowState>();
  bool get _touch => widget.interaction == .touch;

  @override
  Widget build(BuildContext context) => widget.items.isEmpty ? const Div() : LayoutBuilder(builder: _buildBar);

  /// 按可用宽度排列命令，空间不足时为更多按钮预留位置。
  Widget _buildBar(BuildContext context, BoxConstraints constraints) {
    final items = widget.items;
    final panelStyle = MobileActionStyle.toolbar.merge(widget.style).resolveEnvironment(context);
    final actionStyle = widget.actionStyle?.resolveEnvironment(context);
    final labelStyle = (Div.maybeOf(context)?.textStyle ?? const flutter.TextStyle())
        .merge(_label)
        .merge(Style.toTextStyle(panelStyle))
        .merge(actionStyle == null ? null : Style.toTextStyle(actionStyle));
    final widths = _measure(context, items, labelStyle);
    final limit = math.max(0.0, constraints.maxWidth - (panelStyle.padding?.horizontal ?? 0));
    var count = items.length;
    if (widths.fold<double>(0, (a, b) => a + b) > limit) {
      var room = limit - _moreWidth;
      count = 0;
      while (count < widths.length && widths[count] <= room) {
        room -= widths[count++];
      }
    }
    final dark = ThemeModeProvider.isDark(context);
    final ink = dark ? MobileActionStyle.darkInk : MobileActionStyle.ink;
    Widget panel(Widget child) => Div(style: panelStyle, child: child);

    Widget action(MenuItem item, double width, {bool more = false}) {
      if (item.isDivider) {
        return const Divider.line(style: Style(width: 1, height: 20));
      }
      final run = item.disabled ? null : item.onPressed;
      void invoke() {
        if (run == null) return;
        final overflow = _more.currentState;
        if (_touch && overflow != null && overflow.isOpen) {
          overflow.hide();
        } else {
          run();
        }
      }

      final button = Div(
        disabled: run == null,
        style: Style(
          width: width,
          height: _row,
          borderRadius: _touch ? (more ? BorderRadius.circular(_row / 2) : null) : panelStyle.borderRadius,
          alignment: Alignment.center,
          padding: more ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 12),
          opacity: run == null ? MobileActionStyle.disabledOpacity : 1,
          onHover: run == null ? null : Style(bgColor: ink.withValues(alpha: dark ? .08 : .06)),
          onTap: run == null ? null : MobileActionStyle.pressed,
        ).merge(actionStyle),
        event: run == null
            ? null
            : Event(
                config: EventConfig(delayTouchUp: _touch ? Duration.zero : null),
                onTap: (_) => invoke(),
              ),
        semantics: Semantics(
          container: true,
          mergeDescendants: true,
          button: true,
          enabled: run != null,
          expanded: more ? (_more.currentState?.isOpen ?? false) : null,
          label: more ? item.title as String : null,
          onTap: run == null ? null : invoke,
        ),
        child: more
            ? Div(
                key: const ValueKey('floating-toolbar-more'),
                style: Style(width: 18, height: 18, iconSize: 18, iconColor: ink, alignment: .center),
                child: ComponentProvider.of(context).icons?.more,
              )
            : Row(
                mainAxisSize: .min,
                spacing: 8,
                children: [
                  for (final part in _parts(item))
                    if (part is String)
                      Flexible(
                        child: Text(part, style: const Style(maxLines: 1, textOverflow: .ellipsis)),
                      )
                    else
                      Div(style: const Style(width: 20, height: 20), child: part),
                ],
              ),
      );
      return _touch ? TouchAction(enabled: run != null, child: button) : button;
    }

    if (count < items.length && Overlay.maybeOf(context) == null) {
      return panel(
        Div(
          style: const Style(height: _row),
          child: Scroll.sliver(
            primary: false,
            scrollDirection: .horizontal,
            slivers: [
              SliverList(children: [for (var i = 0; i < items.length; i++) action(items[i], widths[i])]),
            ],
          ),
        ),
      );
    }
    final buttons = [for (var i = 0; i < count; i++) action(items[i], widths[i])];
    if (count == items.length) {
      final row = Row(mainAxisSize: .min, children: buttons);
      return panel(_touch ? TouchActionScope(child: row) : row);
    }

    final moreWidth = math.min(limit, _moreWidth);
    // 工具条的无回调项不可执行；独立 Menu 则允许无回调命令只负责关闭面板。
    final rest = [
      for (final item in items.skip(count))
        if (item.isDivider || item.isGroup || item.disabled || item.onPressed != null)
          item
        else
          MenuItem(
            title: item.title,
            leading: item.leading,
            trailing: item.trailing,
            shortcut: item.shortcut,
            style: item.style,
            selected: item.selected,
            disabled: true,
          ),
    ];
    final zh = Localizations.maybeLocaleOf(context)?.languageCode == 'zh';
    final menuStyle = widget.overflowStyle ?? MenuStyle.defaultMobileStyle;
    return _Overflow(
      key: _more,
      interaction: widget.interaction,
      menuStyle: menuStyle,
      enabled: items.any((item) => !item.disabled && item.onPressed != null),
      isAbove: widget.isAbove,
      moreWidth: moreWidth,
      width: widths.skip(count).reduce(math.max).clamp(MobileActionStyle.minWidth, MobileActionStyle.maxWidth),
      height: _menuHeight(context, rest, menuStyle),
      surface: panel,
      row: (open) {
        final row = Row(
          mainAxisSize: .min,
          children: [
            ...buttons,
            action(
              MenuItem(
                title: zh ? (open ? '收起更多操作' : '更多操作') : (open ? 'Hide more actions' : 'More actions'),
                onPressed: () {
                  final overflow = _more.currentState;
                  if (overflow?.isOpen == true) {
                    overflow?.hide();
                  } else {
                    overflow?.show();
                  }
                },
              ),
              moreWidth,
              more: true,
            ),
          ],
        );
        return _touch ? TouchActionScope(child: row) : row;
      },
      items: rest,
    );
  }

  /// 按主栏的文字、图标与间距测量每项宽度。
  static List<double> _measure(BuildContext context, List<MenuItem> items, flutter.TextStyle labelStyle) {
    final painter = flutter.TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
      maxLines: 1,
    );
    try {
      return items.map((item) {
        if (item.isDivider) return 1.0;
        final parts = _parts(item);
        painter.text = TextSpan(text: parts.whereType<String>().join(), style: labelStyle);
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

  static List<Object> _parts(MenuItem item) => [?item.leading, ?item.title, ?item.shortcut?.label, ?item.trailing];

  /// 菜单高度与实际行样式一致，不能按主栏的硬编码行高截断品牌的更多菜单。
  static double _menuHeight(BuildContext context, List<MenuItem> items, MenuStyle menu) {
    final surface = menu.style?.resolveEnvironment(context);
    var height = surface?.padding?.vertical ?? 0.0;
    for (final item in items) {
      final preset = item.isDivider
          ? menu.dividerStyle
          : item.isGroup
          ? menu.groupStyle
          : menu.itemStyle;
      final style = (preset?.merge(item.style) ?? item.style)?.resolveEnvironment(context);
      height +=
          (Style.resolveLength(style?.height ?? style?.minHeight, double.infinity) ?? (item.isDivider ? 1 : _row)) +
          (style?.margin?.vertical ?? 0);
    }
    return height;
  }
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
  required final List<MenuItem> items,
  required final FloatingToolbarInteraction interaction,
  required final MenuStyle menuStyle,
}) extends StatefulWidget {
  @override
  State<_Overflow> createState() => _OverflowState();
}

const _barScale = .9;

class _OverflowState extends State<_Overflow> with SingleTickerProviderStateMixin {
  bool get _touch => widget.interaction == .touch;
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  final _anchor = GlobalKey();
  Key? _menuKey;
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 190),
    reverseDuration: Duration(milliseconds: _touch ? 180 : 115),
  );
  late final _progress = CurvedAnimation(
    parent: _motion,
    curve: Curves.easeOutCubic,
    reverseCurve: _touch ? Curves.easeInOutSine : Curves.easeOutCubic,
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
    // 在退场中途重新打开时也从列表顶部开始。
    _menuKey = UniqueKey();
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
    _motion.reverseDuration = Duration(milliseconds: _touch ? 180 : 115);
    _progress.reverseCurve = _touch ? Curves.easeInOutSine : Curves.easeOutCubic;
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
          scale: _progress.drive(Tween(begin: 1.0, end: _touch ? _barScale : 1.0)),
          child: KeyedSubtree(
            key: const ValueKey('floating-toolbar-bar'),
            // 只淡化按钮，保留主栏的背景模糊。
            child: widget.surface(
              FadeTransition(
                opacity: _progress.drive(Tween(begin: 1.0, end: _touch ? .65 : 1.0)),
                child: widget.row(isOpen),
              ),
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
        final safe = PopupGeometry.viewport(constraints.biggest, media).deflate(8);
        if (safe.isEmpty || box is! RenderBox || anchor is! RenderBox || !anchor.hasSize) return const Div();

        // 主栏的外壳不参加缩放。中途反向也沿用原始的三点中心和最终边界。
        final transform = anchor.getTransformTo(box);
        final inverse = Matrix4.tryInvert(transform);
        if (inverse == null) return const Div();
        final bounds = MatrixUtils.transformRect(transform, Offset.zero & anchor.size);
        final moreX = rtl ? widget.moreWidth / 2 : anchor.size.width - widget.moreWidth / 2;
        final more = MatrixUtils.transformPoint(transform, Offset(moreX, anchor.size.height / 2));
        final bar = _touch
            ? Rect.fromCenter(center: bounds.center, width: bounds.width * _barScale, height: bounds.height * _barScale)
            : Rect.fromCenter(center: more, width: widget.moreWidth, height: bounds.height);
        final width = math.min(widget.width, safe.width);
        final trailing = _touch ? (rtl ? bar.left : bar.right) : more.dx + (rtl ? -8 : 8);
        final left = (rtl ? trailing : trailing - width)
            .clamp(safe.left, math.max(safe.left, safe.right - width))
            .toDouble();
        final overlap = _touch ? bar.height * .8 : bar.height - 4;
        final bottom = (bar.top + overlap).clamp(safe.top, safe.bottom);
        final start = (bar.bottom - overlap).clamp(safe.top, safe.bottom);
        final up = bottom - safe.top, down = safe.bottom - start;
        final preferred = _touch
            ? widget.height
            : math.min(widget.height, 2 * MobileActionStyle.rowHeight + 2 * MobileActionStyle.edge);
        final above = widget.isAbove ? up >= preferred || up >= down : down < preferred && up > down;
        final height = math.min(widget.height, _touch ? safe.height : (above ? up : down));
        if (width <= 0 || height <= 0) return const Div();
        final top = _touch
            ? (above ? bottom - height : start).clamp(safe.top, math.max(safe.top, safe.bottom - height)).toDouble()
            : (above ? bottom - height : start);
        final pivot = Alignment(
          2 * ((more.dx - left) / width).clamp(0.0, 1.0) - 1,
          _touch
              ? 2 * ((more.dy - top) / height).clamp(0.0, 1.0) - 1
              : above
              ? 1
              : -1,
        );

        final panel = Menu(
          key: _menuKey,
          autofocus: false,
          items: widget.items,
          style: widget.menuStyle,
          touchSelection: _touch,
          // 普通命令菜单的品牌行样式不能覆盖选区工具条的独立字号和行高。
          itemStyleBuilder: (_, _) => null,
          itemBuilder: (_, _, row) => row,
          onClose: hide,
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
                    if (_touch)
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
                            scale: _progress.drive(Tween(begin: _touch ? .18 : .62, end: 1.0)),
                            child: TapRegion(
                              onTapOutside: _touch || !isOpen ? null : (_) => hide(),
                              child: KeyedSubtree(key: const ValueKey('floating-toolbar-overflow'), child: panel),
                            ),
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
