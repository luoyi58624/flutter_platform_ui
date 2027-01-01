import 'dart:async';
import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart'
    show
        DatePicker,
        FormModelValueMixin,
        PickerThemeData,
        PickerOption,
        PickerState,
        TimePicker,
        PickerSession,
        TimePickerState,
        Tokens,
        TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show TouchHaptics;
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';

import '../../../app/index.dart';
import '../../skin/index.dart';
import '../picker_field/index.dart' show IosPickerSheet;

part 'date_picker.dart';
part 'multi_picker.dart';
part 'time_picker.dart';
part 'theme.dart';

/// 单列滚轮。停稳时按中心行的业务值提交，点击、方向键和读屏调节使用同一选择逻辑。
///
/// 传 value 设置初值，或传 modelValue 双向绑定。无效值只在界面回退到首个可选项，
/// 不主动修改外部数据；用户停止在禁用项上时沿滚动方向寻找下一项。
///
/// 默认显示五行，行高会随系统文字缩放增大。
class const IosPicker<T extends Object>({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 非空、值唯一的单列选项。自定义标签可通过 PickerOption.semanticLabel 命名。
  required final List<PickerOption<T>> items,

  /// 禁止滚动、点击与键盘调节。
  final bool disabled = false,

  /// 初次挂载时请求焦点。
  final bool autofocus = false,

  /// 外部焦点节点，由调用方释放。
  final FocusNode? focusNode,

  /// 读屏时的列名称。
  final String? semanticLabel,

  /// 可见行数，使用奇数使选中行始终居中。
  final int visibleItemCount = 5,

  /// 滚轮外观，文字与图标样式由行继承。
  final Style? style,
}) extends ModelValue<T> {
  this : assert(visibleItemCount > 0 && visibleItemCount % 2 == 1);

  @override
  State<IosPicker<T>> createState() => _PickerState<T>();
}

class _PickerState<T extends Object> extends State<IosPicker<T>>
    with ModelValueMixin<IosPicker<T>, T>, FormModelValueMixin<IosPicker<T>, T> {
  List<PickerOption<T>> get _items {
    if (widget.items.isEmpty) throw FlutterError('IosPicker 至少需要一个选项。');
    return widget.items;
  }

  @override
  T get defaultValue => _items.firstWhere((item) => !item.disabled, orElse: () => _items.first).value;

  @override
  Widget build(BuildContext context) {
    final items = _items;
    assert(items.map((item) => item.value).toSet().length == items.length, '滚轮中每个选项的值必须唯一。');
    final current = items.indexWhere((item) => !item.disabled && item.value == value);
    final index = current < 0 ? items.indexWhere((item) => !item.disabled) : current;
    return _WheelGroup(
      visibleItemCount: widget.visibleItemCount,
      style: widget.style,
      theme: ._of(context, widget.style),
      columns: [
        _Wheel.options(
          items,
          index,
          setValue,
          disabled: widget.disabled,
          autofocus: widget.autofocus,
          focusNode: widget.focusNode,
          label: widget.semanticLabel,
        ),
      ],
    );
  }
}

/// 多列共用的默认选中带。自定义装饰使用 [IosPickerThemeData.selectionOverlay]。
class const IosPickerDefaultSelectionOverlay({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    return Div(
      style: .new(
        borderRadius: .circular(ControlSkin.of(context).pickerRadius),
        bgColor: vars.textColor.withValues(alpha: vars.isDark ? .15 : .075),
        border: MediaQuery.highContrastOf(context) ? .all(borderColor: vars.textColor) : null,
      ),
    );
  }
}

/// 日期、时长和普通滚轮共用一条选中带；它不随滚动内容移动，也不参与命中。
class const _WheelGroup({
  required final List<_Wheel> columns,
  required final IosPickerThemeData theme,
  final Style? style,
  final int visibleItemCount = 5,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    IosComponents.of(context);
    final vars = Div.of(context);
    final itemStyle = theme.itemStyle;
    final height = itemStyle?.minHeight ?? itemStyle?.height;
    final min = height is num && height.isFinite ? height.toDouble() : 36.0;
    final fontSize = itemStyle?.fontSize ?? style?.fontSize ?? 21;
    final extent = math.max(min, MediaQuery.textScalerOf(context).scale(fontSize) * 1.25 + 6);
    return Div(
      style: Style(fontSize: 21, color: vars.textColor, lineHeight: 1.15).merge(style),
      child: SizedBox(
        height: extent * visibleItemCount,
        child: Stack(
          fit: .expand,
          children: [
            Center(
              child: IgnorePointer(
                child: SizedBox(
                  width: .infinity,
                  height: extent,
                  child: theme.selectionOverlay ?? const IosPickerDefaultSelectionOverlay(),
                ),
              ),
            ),
            Row(
              children: [
                for (final column in columns)
                  Expanded(
                    flex: column.flex,
                    child: Row(
                      children: [
                        Expanded(
                          child: _WheelView(column: column, extent: extent, itemStyle: itemStyle),
                        ),
                        if (column.unit case final unit?)
                          ExcludeSemantics(
                            child: Div(
                              style: const .new(maxWidth: 32, fontSize: 13, maxLines: 1, textOverflow: .ellipsis),
                              child: unit,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 用索引描述列，长年份区间仅按需构建可见行，不预分配整列 Widget。
class const _Wheel({
  required final int index,
  required final int count,
  required final String Function(int index) textAt,
  required final ValueChanged<int> onSelected,
  required final bool disabled,
  final bool readOnly = false,
  final bool Function(int index)? disabledAt,
  final Object Function(int index)? childAt,
  final bool autofocus = false,
  final FocusNode? focusNode,
  final String? semanticLabel,
  final int flex = 1,
  final String? unit,
}) {
  bool get locked => disabled || readOnly;

  /// 单列与级联列用相同的选项和读屏文本；没有有效值的列只读，空列显示占位。
  static _Wheel options<T extends Object>(
    List<PickerOption<T>> items,
    int index,
    ValueChanged<T> select, {
    required bool disabled,
    required bool autofocus,
    bool readOnly = false,
    FocusNode? focusNode,
    Object? label,
  }) => .new(
    index: math.max(0, index),
    count: math.max(1, items.length),
    disabled: disabled || index < 0,
    readOnly: readOnly,
    autofocus: autofocus,
    focusNode: focusNode,
    semanticLabel: label is String ? label : null,
    disabledAt: (i) => items.isEmpty || items[i].disabled,
    textAt: (i) => items.isEmpty ? '—' : items[i].text,
    childAt: (i) => items.isEmpty ? '—' : items[i].label ?? items[i].value.toString(),
    onSelected: (i) => select(items[i].value),
  );

  /// 从指定行起查找可用项，不跨越首尾边界。
  int? find(int start, int step) {
    for (var i = start; i >= 0 && i < count; i += step) {
      if (disabledAt?.call(i) != true) return i;
    }
    return null;
  }
}

class const _WheelView({required final _Wheel column, required final double extent, final Style? itemStyle})
    extends StatefulWidget {
  @override
  State<_WheelView> createState() => _WheelViewState();
}

class _WheelViewState extends State<_WheelView> {
  _Wheel get column => widget.column;
  late final _controller = FixedExtentScrollController(initialItem: column.index, keepScrollOffset: false);
  final _contacts = <int>{};
  final _haptics = TouchHaptics();
  int? _feedbackIndex;
  int? _animateTo;
  bool _waitingForRelease = false;
  bool _syncPending = false;

  @override
  void didUpdateWidget(_WheelView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.column;
    if (column.locked) {
      _contacts.clear();
      _waitingForRelease = false;
    }
    if (before.index != column.index ||
        before.count != column.count ||
        before.locked != column.locked ||
        oldWidget.extent != widget.extent) {
      _syncPosition();
    }
  }

  /// 日期联动和外部赋值要等新尺寸布局后再对齐，不能用旧任务打断新一轮拖动。
  void _syncPosition() {
    if (_syncPending) return;
    _syncPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final animate = _animateTo == column.index && MediaQuery.maybeDisableAnimationsOf(context) != true;
      _animateTo = null;
      if (_controller.hasClients && (column.locked || _contacts.isEmpty)) {
        final target = column.index * widget.extent;
        if ((_controller.offset - target).abs() > .01) {
          if (animate) {
            _controller.animateToItem(
              column.index,
              duration: const .new(milliseconds: 180),
              curve: Curves.easeOutCubic,
            );
          } else {
            _controller.jumpToItem(column.index);
          }
        }
      }
      _syncPending = false;
    });
    // 禁用末项可能退回原值，模型没有变化时也需要执行上面的校正。
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _select(int? index, {bool animate = true}) {
    if (!mounted || column.locked || index == null || index < 0 || index >= column.count) return;
    if (column.disabledAt?.call(index) == true) return;
    _animateTo = animate && column.index != index ? index : null;
    column.onSelected(index);
  }

  /// 按住减速中的滚轮也会产生 ScrollEnd。此时既不提交中途经过的日期，也不吸走手指。
  /// 用通知而不是 onSelectedItemChanged：放手后同一索引再次停稳也必须能提交。
  bool _scroll(ScrollNotification event) {
    if (event.depth != 0 || column.locked || _syncPending) return false;
    final metrics = event.metrics;
    if (metrics is! FixedExtentMetrics) return false;
    if (event is ScrollUpdateNotification) {
      final i = metrics.itemIndex;
      if (_feedbackIndex != null && i != _feedbackIndex && i < column.count && column.disabledAt?.call(i) != true) {
        _feedbackIndex = i;
        _haptics.selection();
      }
    } else if (event is ScrollEndNotification) {
      _waitingForRelease = true;
      // 等 ScrollPosition 完成活动交接，区分按停、继续滚动与真正静止。
      scheduleMicrotask(_commitIfIdle);
    }
    return false;
  }

  void _release(int pointer) {
    _contacts.remove(pointer);
    if (_waitingForRelease) scheduleMicrotask(_commitIfIdle);
  }

  void _commitIfIdle() {
    if (!mounted || !_waitingForRelease || _contacts.isNotEmpty || !_controller.hasClients) return;
    if (_controller.position.isScrollingNotifier.value) return;
    _waitingForRelease = false;
    _feedbackIndex = null;
    _settled(_controller.selectedItem);
  }

  /// 拖动期间只预览，停到禁用项时优先继续向前寻找，末端则反向回退。
  void _settled(int index) {
    if (_syncPending || !mounted || column.locked || index == column.index) return;
    final step = index > column.index ? 1 : -1;
    final next = column.find(index, step) ?? column.find(index, -step);
    if (next != index) _syncPosition();
    _select(next, animate: next != index);
  }

  void _key(KeyEventDetails event) {
    if (column.locked || event.defaultPrevented) return;
    final target = switch (event.logicalKey) {
      .arrowUp => (column.index - 1, -1),
      .arrowDown => (column.index + 1, 1),
      .home => (0, 1),
      .end => (column.count - 1, -1),
      _ => null,
    };
    if (target == null) return;
    _select(column.find(target.$1, target.$2));
    event.preventDefault();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final contrast = MediaQuery.highContrastOf(context);
    final source = column;
    // 读屏和虚拟行都可能保留旧回调。同一序号在新分支可能已经是另一项。
    void select(int index) {
      if (mounted && identical(source, column)) _select(index);
    }

    final current = column.index;
    final behavior = ScrollConfiguration.of(context);
    final next = column.locked ? null : column.find(current + 1, 1);
    final previous = column.locked ? null : column.find(current - 1, -1);
    return Div(
      focusNode: column.focusNode,
      autofocus: column.autofocus,
      disabled: column.disabled,
      style: .new(
        onDisabled: const .new(opacity: .42),
        onFocusVisible: .new(outline: .new(outlineColor: Div.of(context).primary, outlineWidth: 2, outlineOffset: -2)),
      ),
      event: column.locked
          ? null
          : .new(
              onKeyDown: _key,
              onKeyRepeat: _key,
              onPointerDown: (event) {
                if (!_contacts.add(event.pointer)) return;
                _animateTo = null;
                _haptics.reset();
                _feedbackIndex = TouchHaptics.accepts(event.pointerEvent) ? _controller.selectedItem : null;
              },
              onPointerUp: (event) => _release(event.pointer),
              onPointerCancel: (event) => _release(event.pointer),
              onPointerSignal: (event) {
                if (!_controller.hasClients) return;
                final delta = event.remainingPrimaryDelta(.vertical);
                final position = _controller.position;
                // SDK 会消费当前列内的滚轮信号。只有越过首尾时，才交给外面的 core Scroll。
                if (delta < 0 && position.extentBefore > 0 || delta > 0 && position.extentAfter > 0) {
                  event.stopPropagation();
                }
              },
              // SDK 滚轮和外层的 core Scroll 使用两套路由，同一次纵向拖动只应由滚轮消费。
              onVerticalDragStart: column.count < 2 ? null : (event) => event.eagerGesture(cancelSelfTap: true),
            ),
      semantics: .new(
        container: true,
        properties: .new(
          slider: true,
          enabled: !column.disabled,
          readOnly: column.readOnly,
          label: column.semanticLabel,
          value: column.textAt(current),
          increasedValue: next == null ? null : column.textAt(next),
          decreasedValue: previous == null ? null : column.textAt(previous),
          onIncrease: next == null ? null : () => select(next),
          onDecrease: previous == null ? null : () => select(previous),
        ),
      ),
      child: ExcludeSemantics(
        child: IgnorePointer(
          ignoring: column.locked,
          child: NotificationListener<ScrollNotification>(
            onNotification: _scroll,
            child: ListWheelScrollView.useDelegate(
              controller: _controller,
              physics: const FixedExtentScrollPhysics(parent: BouncingScrollPhysics()),
              scrollBehavior: behavior.copyWith(dragDevices: {...behavior.dragDevices, .mouse}, scrollbars: false),
              itemExtent: widget.extent,
              diameterRatio: 1.5,
              useMagnifier: true,
              magnification: 1.04,
              overAndUnderCenterOpacity: contrast ? .8 : .46,
              childDelegate: ListWheelChildBuilderDelegate(
                childCount: column.count,
                builder: (context, index) {
                  final disabled = column.disabledAt?.call(index) == true;
                  return Div(
                    disabled: disabled,
                    selected: index == current,
                    event: disabled
                        ? null
                        : .new(config: const .new(tapCancelDistance: 6), onTap: (_) => select(index)),
                    style: Style(
                      alignment: .center,
                      maxLines: 1,
                      softWrap: false,
                      textOverflow: .ellipsis,
                      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
                      // 非中心行已有透视淡化，禁用时不要再叠加一层很低的透明度。
                      onDisabled: .new(opacity: contrast ? .8 : .62),
                    ).merge(widget.itemStyle),
                    child: column.childAt?.call(index) ?? column.textAt(index),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
