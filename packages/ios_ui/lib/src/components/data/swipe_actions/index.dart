import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart' show HapticFeedback, LogicalKeyboardKey;

import '../../../app/index.dart';
import '../../skin/glass.dart';
import '../../skin/index.dart';

part 'ios18.dart';
part 'ios26.dart';

/// 露出操作的逻辑边缘，随阅读方向翻转。
enum CupertinoSwipeSide { leading, trailing }

/// 侧滑操作。每一侧的第一项靠近外边缘，也是开启全滑执行时的候选项。
@immutable
class CupertinoSwipeAction {
  /// [label] 供视觉和辅助功能使用；有图标时仍保留读屏文字。
  const CupertinoSwipeAction({
    required this.label,
    required this.onPressed,
    this.icon,
    this.color,
    this.isDestructive = false,
  }) : assert(label != '');

  /// 同一行内使用不同的名称，便于通过读屏的操作列表选择。
  final String label;

  /// 可选的自定义图标。图标继承按钮的前景色。
  final Widget? icon;

  /// 为空即禁用，全滑也不会跳过它去执行其他项。
  final VoidCallback? onPressed;

  /// 背景色。省略时使用强调色或破坏性操作的系统红色。
  final Color? color;

  /// 是否为破坏性操作；只负责颜色，业务确认由回调处理。
  final bool isDestructive;
}

/// 从外部打开或收起一行。仅在绑定期间持有行的引用，一个控制器对应一个行。
class CupertinoSwipeActionsController {
  _SwipeState? _owner;

  /// 当前露出的操作侧。拖动中仍返回上一次停靠位置。
  CupertinoSwipeSide? get side => _owner?._target;

  /// 展开指定侧，不执行操作。未挂载、无操作或禁用时返回 false。
  bool open(CupertinoSwipeSide side) => _owner?._settle(side) ?? false;

  /// 取消当前手势并收起。
  void close() => _owner?._settle(null);

  void _attach(_SwipeState state) {
    assert(_owner == null, '一个 CupertinoSwipeActionsController 只能绑定一行');
    _owner = state;
  }
}

/// 给任意有限宽度的列表行增加两侧操作，不接管纵向滚动。
///
/// 短滑露出按钮，点正文或别处收起。按住已露出的按钮可滑到另一项后松手。
/// 只有显式启用 [allowsFullSwipe]、滑过阈值且松手时，才执行对应侧的第一项。
class CupertinoSwipeActions extends StatefulWidget {
  /// 动态列表应把代表业务数据的 key 放在本组件上，避免状态跟随位置移动。
  const CupertinoSwipeActions({
    super.key,
    required this.child,
    this.leading = const [],
    this.trailing = const [],
    this.controller,
    this.actionExtent = 78,
    this.allowsFullSwipe = false,
    this.disabled = false,
    this.onChanged,
  }) : assert(actionExtent > 0 && actionExtent < double.infinity);

  /// 静止状态可操作的行。
  final Widget child;

  /// 分别从阅读起点和终点向内排列，建议每侧不超过三个短操作。
  final List<CupertinoSwipeAction> leading, trailing;

  /// 可从键盘命令、编辑按钮等位置主动展开或收起。
  final CupertinoSwipeActionsController? controller;

  /// 单个按钮的期望宽度。多项在窄屏上自动收缩，保留正文的关闭区域。
  final double actionExtent;

  /// 是否允许继续拉过露出位置，松手执行第一项。默认关闭。
  final bool allowsFullSwipe;

  /// 禁用侧滑和辅助操作，不影响正文自身的按钮。
  final bool disabled;

  /// 停靠目标改变时回调，收起传 null；逐帧拖动不会重复触发。
  final ValueChanged<CupertinoSwipeSide?>? onChanged;

  @override
  State<CupertinoSwipeActions> createState() => _SwipeState();
}

typedef _ActionSkin = ({EdgeInsets? margin, BorderRadius? radius, List<BoxShadow>? shadow, Style pressed});

class _SwipeState extends State<CupertinoSwipeActions> with SingleTickerProviderStateMixin {
  // 用菜单宽度为单位，正数表示 leading，尺寸改变后仍能对齐停靠位置。
  late final _offset = AnimationController.unbounded(vsync: this);
  CupertinoSwipeSide? _target;
  double? _down;
  double _origin = 0;
  bool _dragging = false, _armed = false;
  bool _reserveBackEdge = false;
  FocusNode? _returnFocus;

  List<CupertinoSwipeAction> _items(CupertinoSwipeSide side) => side == .leading ? widget.leading : widget.trailing;
  CupertinoSwipeSide _side(double value) => value > 0 ? .leading : .trailing;
  double _extent(double width, CupertinoSwipeSide side) =>
      math.min(width * .72, widget.actionExtent * _items(side).length);
  double _pixels(double width) => _offset.value * _extent(width, _side(_offset.value));

  @override
  void initState() {
    super.initState();
    widget.controller?._attach(this);
  }

  @override
  void didUpdateWidget(CupertinoSwipeActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller?._owner = null;
      widget.controller?._attach(this);
    }
    if (widget.disabled ||
        _target != null && _items(_target!).isEmpty ||
        _offset.value != 0 && _items(_side(_offset.value)).isEmpty) {
      _target = null;
      _reset();
      _offset.value = 0;
    }
  }

  void _reset() {
    _down = null;
    _dragging = _armed = false;
  }

  /// 键盘打开时把焦点交给第一个可用操作，收起后还给原来的行。
  void _openFromKeyboard(CupertinoSwipeSide side) {
    if (!_items(side).any((item) => item.onPressed != null)) return;
    _returnFocus ??= FocusManager.instance.primaryFocus;
    _settle(side);
  }

  bool _settle(CupertinoSwipeSide? target) {
    if (target != null && (widget.disabled || _items(target).isEmpty)) return false;
    final changed = _target != target;
    _target = target;
    _reset();
    final value = switch (target) {
      .leading => 1.0,
      .trailing => -1.0,
      null => 0.0,
    };
    void restore() {
      if (!mounted || _target != null || _returnFocus == null) return;
      final node = _returnFocus!;
      _returnFocus = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _target == null && node.context != null && node.canRequestFocus) node.requestFocus();
      });
    }

    if (MediaQuery.disableAnimationsOf(context) || value == _offset.value) {
      _offset.value = value;
      restore();
    } else {
      _offset
          .animateTo(value, duration: const .new(milliseconds: 230), curve: Curves.easeOutCubic)
          .then((_) => restore());
    }
    if (changed) widget.onChanged?.call(target);
    return true;
  }

  void _activate(CupertinoSwipeAction action) {
    if (widget.disabled || action.onPressed == null) return;
    _settle(null);
    action.onPressed!();
  }

  /// 页面边缘由返回手势优先认领，不能用行首按钮覆盖这个入口。
  bool _atBackEdge(Offset global, bool rtl) {
    final route = ModalRoute.of(context);
    if (route is! PageRoute || !route.popGestureEnabled) return false;
    final bounds = route.navigator?.context.findRenderObject();
    if (bounds is! RenderBox || !bounds.hasSize) return false;
    final safe = MediaQuery.paddingOf(context);
    final x = bounds.globalToLocal(global).dx;
    return (rtl ? bounds.size.width - x : x) <= math.max(24.0, rtl ? safe.right : safe.left);
  }

  /// 穿过全滑阈值时只保留边缘操作；反向移回即可撤销。不允许全滑时提供橡皮筋阻力。
  void _move(double delta, double width, bool touch) {
    final position = _origin + delta;
    final side = _side(position);
    final extent = _extent(width, side);
    final actions = _items(side);
    if (extent == 0) {
      _armed = false;
      _offset.value = 0;
      return;
    }
    final full = widget.allowsFullSwipe && actions.first.onPressed != null;
    final distance = position.abs();
    final excess = math.max(0.0, distance - extent);
    final reveal = !full && excess > 0 ? extent + 32 * excess / (excess + 80) : math.min(distance, width);
    final threshold = math.max(width * .62, extent + width * .12);
    final armed = full && reveal >= threshold - (_armed ? 8 : 0);
    if (armed && !_armed && touch) HapticFeedback.selectionClick();
    _armed = armed;
    _offset.value = position.sign * reveal / extent;
  }

  void _end(double velocity) {
    if (!_dragging) return;
    final side = _side(_offset.value);
    final away = velocity * _offset.value.sign;
    final items = _items(side);
    if (_armed && widget.allowsFullSwipe && items.isNotEmpty && items.first.onPressed != null && away > -400) {
      _activate(items.first);
      return;
    }
    _settle((away.abs() > 400 ? away > 0 : _offset.value.abs() >= .5) ? side : null);
  }

  @override
  void dispose() {
    widget.controller?._owner = null;
    _offset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == .rtl;
    final sign = rtl ? -1.0 : 1.0;
    final skin = ControlSkin.of(context);
    final active = !widget.disabled && (widget.leading.isNotEmpty || widget.trailing.isNotEmpty);
    final customActions = <CustomSemanticsAction, VoidCallback>{
      if (active)
        for (final action in [...widget.leading, ...widget.trailing])
          if (action.onPressed != null) .new(label: action.label): () => _activate(action),
    };
    return CallbackShortcuts(
      bindings: {
        if (active && widget.leading.isNotEmpty)
          SingleActivator(rtl ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft, alt: true): () =>
              _openFromKeyboard(.leading),
        if (active && widget.trailing.isNotEmpty)
          SingleActivator(rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight, alt: true): () =>
              _openFromKeyboard(.trailing),
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          if (!constraints.hasBoundedWidth || width <= 0) return widget.child;
          double logical(double x) => rtl ? width - x : x;
          return Div(
            style: .new(width: width, clipBehavior: .hardEdge),
            semantics: customActions.isEmpty ? null : .new(properties: .new(customSemanticsActions: customActions)),
            event: !active
                ? null
                : .new(
                    behavior: .opaque,
                    config: .touchDrag,
                    onDragDown: (event) {
                      if (_dragging || event.defaultPrevented) return;
                      final x = logical(event.localX);
                      final exposed = _pixels(width);
                      // 操作区的触摸留给 TouchActionScope 滑选。
                      _down = x < exposed || x > width + exposed ? null : x;
                      _reserveBackEdge =
                          _offset.value == 0 && widget.leading.isNotEmpty && _atBackEdge(event.globalPosition, rtl);
                    },
                    onHorizontalDragStart: (event) {
                      final start = _down;
                      if (start == null || event.defaultPrevented) return;
                      final delta = logical(event.localX) - start;
                      if (_offset.value == 0 && (_items(_side(delta)).isEmpty || delta > 0 && _reserveBackEdge)) return;
                      if (!event.eagerGesture(cancelSelfTap: true)) return;
                      event.stopPropagation();
                      _offset.stop();
                      _origin = _pixels(width);
                      _dragging = true;
                      _move(delta, width, event.pointerEvent.kind == .touch);
                    },
                    onHorizontalDragUpdate: (event) {
                      if (!_dragging) return;
                      event.stopPropagation();
                      _move(logical(event.localX) - _down!, width, event.pointerEvent.kind == .touch);
                    },
                    onHorizontalDragEnd: (event) => _end((event.primaryVelocity ?? 0) * sign),
                    onHorizontalDragCancel: (_) {
                      if (_dragging) _settle(_target);
                    },
                  ),
            child: AnimatedBuilder(
              animation: _offset,
              child: widget.child,
              builder: (context, child) {
                final exposed = _pixels(width).clamp(-width, width);
                final open = exposed != 0;
                final side = _side(exposed);
                final left = (side == .leading) != rtl;
                return TapRegion(
                  enabled: open && !_dragging,
                  onTapOutside: (_) {
                    _returnFocus = null;
                    _settle(null);
                  },
                  child: CallbackShortcuts(
                    bindings: {if (open) const SingleActivator(LogicalKeyboardKey.escape): () => _settle(null)},
                    child: Stack(
                      fit: .passthrough,
                      children: [
                        FractionalTranslation(
                          translation: .new(exposed * sign / width, 0),
                          child: Div(
                            event: open ? .new(behavior: .opaque, onTap: (_) => _settle(null)) : null,
                            child: IgnorePointer(
                              ignoring: open,
                              child: ExcludeFocus(excluding: open, child: child!),
                            ),
                          ),
                        ),
                        if (open)
                          Positioned(
                            top: 0,
                            bottom: 0,
                            left: left ? 0 : null,
                            right: left ? null : 0,
                            width: exposed.abs(),
                            child: TouchActionScope(
                              child: Row(
                                textDirection: left ? .ltr : .rtl,
                                crossAxisAlignment: .stretch,
                                children: [
                                  for (final item in (_armed ? _items(side).take(1) : _items(side)))
                                    Expanded(child: _button(context, item, skin)),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _button(BuildContext context, CupertinoSwipeAction item, ControlSkin skin) {
    final enabled = item.onPressed != null;
    final autofocus =
        _returnFocus != null &&
        _target != null &&
        _items(_target!).where((i) => i.onPressed != null).firstOrNull == item;
    final vars = Div.of(context);
    final color = item.color ?? (item.isDestructive ? CupertinoColors.systemRed.resolveFrom(context) : vars.primary);
    final appearance = skin.liquid ? _ios26(vars, glass: skin.canUseGlass(context)) : _ios18;
    final foreground = color.computeLuminance() > .48 ? const Color(0xff111111) : const Color(0xffffffff);
    void press() => _activate(item);
    return TouchAction(
      enabled: enabled,
      child: Div(
        disabled: !enabled,
        autofocus: autofocus,
        semantics: .new(
          container: true,
          button: true,
          label: item.label,
          enabled: enabled,
          onTap: enabled ? press : null,
        ),
        event: !enabled
            ? null
            : .new(
                behavior: .opaque,
                config: const .new(keyboardActivation: .button),
                onTap: (_) => press(),
              ),
        style: .new(
          margin: appearance.margin,
          borderRadius: appearance.radius,
          bgColor: color,
          color: foreground,
          iconColor: foreground,
          iconSize: 21,
          fontSize: 14,
          fontWeight: .w600,
          alignment: .center,
          clipBehavior: .antiAlias,
          onDisabled: const .new(opacity: .4),
          cursor: enabled ? SystemMouseCursors.click : null,
          boxShadow: appearance.shadow,
          onTap: appearance.pressed,
          onFocusVisible: .new(outline: .new(outlineColor: foreground, outlineWidth: 2, outlineOffset: -3)),
        ),
        child: ExcludeSemantics(
          child: FittedBox(
            fit: .scaleDown,
            child: Padding(
              padding: const .symmetric(horizontal: 6),
              child: item.icon ?? Div(child: item.label),
            ),
          ),
        ),
      ),
    );
  }
}
