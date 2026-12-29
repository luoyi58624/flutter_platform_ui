import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show DatePicker, FormModelValueMixin, PickerOption;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import 'components.dart';

part 'date_picker.dart';

/// 单列滚轮。停稳时按中心行的业务值提交，点击、方向键和读屏调节使用同一选择逻辑。
///
/// 传 value 设置初值，或传 modelValue 双向绑定。无效值只在界面回退到首个可选项，
/// 不主动修改外部数据；用户停止在禁用项上时沿滚动方向寻找下一项。
class CupertinoPicker<T extends Object> extends ModelValue<T> {
  /// 默认显示五行，行高会随系统文字缩放增大。
  const CupertinoPicker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    required this.items,
    this.disabled = false,
    this.autofocus = false,
    this.focusNode,
    this.semanticLabel,
    this.itemExtent = 36,
    this.visibleItemCount = 5,
    this.style,
  }) : assert(itemExtent > 0 && itemExtent < double.infinity),
       assert(visibleItemCount > 0 && visibleItemCount % 2 == 1);

  /// 非空、值唯一的单列选项。自定义标签可通过 PickerOption.semanticLabel 命名。
  final List<PickerOption<T>> items;

  /// 禁止滚动、点击与键盘调节。
  final bool disabled;

  /// 初次挂载时请求焦点。
  final bool autofocus;

  /// 外部焦点节点，由调用方释放。
  final FocusNode? focusNode;

  /// 读屏时的列名称。
  final String? semanticLabel;

  /// 每行的最小高度。
  final double itemExtent;

  /// 可见行数，使用奇数使选中行始终居中。
  final int visibleItemCount;

  /// 滚轮外观，文字与图标样式由行继承。
  final Style? style;

  @override
  State<CupertinoPicker<T>> createState() => _PickerState<T>();
}

class _PickerState<T extends Object> extends State<CupertinoPicker<T>>
    with ModelValueMixin<CupertinoPicker<T>, T>, FormModelValueMixin<CupertinoPicker<T>, T> {
  List<PickerOption<T>> get _items {
    if (widget.items.isEmpty) throw FlutterError('CupertinoPicker 至少需要一个选项。');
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
      itemExtent: widget.itemExtent,
      visibleItemCount: widget.visibleItemCount,
      style: widget.style,
      columns: [
        .new(
          index: math.max(0, index),
          count: items.length,
          disabled: widget.disabled || index < 0,
          autofocus: widget.autofocus,
          focusNode: widget.focusNode,
          semanticLabel: widget.semanticLabel,
          disabledAt: (i) => items[i].disabled,
          textAt: (i) => items[i].text,
          childAt: (i) => items[i].label ?? items[i].value.toString(),
          onSelected: (i) => setValue(items[i].value),
        ),
      ],
    );
  }
}

/// 三列日期和普通滚轮共用一条选中带；它不随滚动内容移动，也不参与命中。
class _WheelGroup extends StatelessWidget {
  const _WheelGroup({required this.itemExtent, required this.visibleItemCount, required this.columns, this.style});

  final double itemExtent;
  final int visibleItemCount;
  final List<_Wheel> columns;
  final Style? style;

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final extent = math.max(itemExtent, MediaQuery.textScalerOf(context).scale(style?.fontSize ?? 21) * 1.25 + 6);
    final contrast = MediaQuery.highContrastOf(context);
    return Div(
      style: Style(fontSize: 21, color: vars.textColor, lineHeight: 1.15).merge(style),
      child: SizedBox(
        height: extent * visibleItemCount,
        child: Stack(
          fit: .expand,
          children: [
            Center(
              child: Div(
                style: .new(
                  width: '100%',
                  height: extent,
                  borderRadius: .circular(modern ? 999 : 9),
                  bgColor: vars.textColor.withValues(alpha: vars.isDark ? .15 : .075),
                  border: contrast ? .all(borderColor: vars.textColor) : null,
                ),
              ),
            ),
            Row(
              children: [
                for (final column in columns)
                  Expanded(
                    child: _WheelView(column: column, extent: extent, contrast: contrast),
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
class _Wheel {
  const _Wheel({
    required this.index,
    required this.count,
    required this.textAt,
    required this.onSelected,
    required this.disabled,
    this.disabledAt,
    this.childAt,
    this.autofocus = false,
    this.focusNode,
    this.semanticLabel,
  });

  final int index, count;
  final bool disabled, autofocus;
  final FocusNode? focusNode;
  final String? semanticLabel;
  final bool Function(int index)? disabledAt;
  final String Function(int index) textAt;
  final Object Function(int index)? childAt;
  final ValueChanged<int> onSelected;

  /// 从指定行起查找可用项，不跨越首尾边界。
  int? find(int start, int step) {
    for (var i = start; i >= 0 && i < count; i += step) {
      if (disabledAt?.call(i) != true) return i;
    }
    return null;
  }
}

class _WheelView extends StatefulWidget {
  const _WheelView({required this.column, required this.extent, required this.contrast});

  final _Wheel column;
  final double extent;
  final bool contrast;

  @override
  State<_WheelView> createState() => _WheelViewState();
}

class _WheelViewState extends State<_WheelView> {
  _Wheel get column => widget.column;
  late final _controller = FixedExtentScrollController(initialItem: column.index, keepScrollOffset: false);
  bool _syncPending = false;

  @override
  void didUpdateWidget(_WheelView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.column;
    if (before.index != column.index ||
        before.count != column.count ||
        before.disabled != column.disabled ||
        oldWidget.extent != widget.extent) {
      _syncPosition();
    }
  }

  /// 等新月份的行数和行高完成布局再对齐。忽略校正产生的停靠通知，避免回写旧值。
  void _syncPosition() {
    if (_syncPending) return;
    _syncPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_controller.hasClients && _controller.offset != column.index * widget.extent) {
        _controller.jumpToItem(column.index);
      }
      _syncPending = false;
    });
  }

  void _select(int? index) {
    if (!mounted || column.disabled || index == null || index < 0 || index >= column.count) return;
    if (column.disabledAt?.call(index) == true) return;
    column.onSelected(index);
  }

  /// 拖动期间只预览，停到禁用项时优先继续向前寻找，末端则反向回退。
  void _settled(int index) {
    if (_syncPending || !mounted || column.disabled || index == column.index) return;
    final step = index > column.index ? 1 : -1;
    final next = column.find(index, step) ?? column.find(index, -step);
    if (next != index) _syncPosition();
    _select(next);
  }

  void _key(KeyEventDetails event) {
    if (column.disabled || event.defaultPrevented) return;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp) {
      _select(column.find(column.index - 1, -1));
    } else if (key == LogicalKeyboardKey.arrowDown) {
      _select(column.find(column.index + 1, 1));
    } else if (key == LogicalKeyboardKey.home) {
      _select(column.find(0, 1));
    } else if (key == LogicalKeyboardKey.end) {
      _select(column.find(column.count - 1, -1));
    } else {
      return;
    }
    event.preventDefault();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = column.index;
    final next = column.disabled ? null : column.find(current + 1, 1);
    final previous = column.disabled ? null : column.find(current - 1, -1);
    return Div(
      focusNode: column.focusNode,
      autofocus: column.autofocus,
      disabled: column.disabled,
      style: .new(
        onDisabled: const .new(opacity: .42),
        onFocusVisible: .new(outline: .new(outlineColor: Div.of(context).primary, outlineWidth: 2, outlineOffset: -2)),
      ),
      event: .new(onKeyDown: _key, onKeyRepeat: _key),
      semantics: .new(
        container: true,
        exclude: true,
        properties: .new(
          slider: true,
          enabled: !column.disabled,
          label: column.semanticLabel,
          value: column.textAt(current),
          increasedValue: next == null ? null : column.textAt(next),
          decreasedValue: previous == null ? null : column.textAt(previous),
          onIncrease: next == null ? null : () => _select(next),
          onDecrease: previous == null ? null : () => _select(previous),
        ),
      ),
      child: IgnorePointer(
        ignoring: column.disabled,
        child: ListWheelScrollView.useDelegate(
          controller: _controller,
          physics: const FixedExtentScrollPhysics(),
          itemExtent: widget.extent,
          diameterRatio: 1.5,
          useMagnifier: true,
          magnification: 1.04,
          overAndUnderCenterOpacity: widget.contrast ? .8 : .46,
          changeReportingBehavior: .onScrollEnd,
          onSelectedItemChanged: _settled,
          childDelegate: ListWheelChildBuilderDelegate(
            childCount: column.count,
            builder: (context, index) {
              final disabled = column.disabledAt?.call(index) == true;
              return Div(
                disabled: disabled,
                event: disabled ? null : .new(config: const .new(tapCancelDistance: 6), onTap: (_) => _select(index)),
                style: .new(
                  alignment: .center,
                  maxLines: 1,
                  softWrap: false,
                  textOverflow: .ellipsis,
                  cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
                  // 非中心行已有透视淡化，禁用时不要再叠加一层很低的透明度。
                  onDisabled: .new(opacity: widget.contrast ? .8 : .62),
                ),
                child: column.childAt?.call(index) ?? column.textAt(index),
              );
            },
          ),
        ),
      ),
    );
  }
}
