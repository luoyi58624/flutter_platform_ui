import 'dart:async';

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show LoadingWidget, Switch;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized, useValueNotifier;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/contrast.dart';
import '../../../commons/ripple/index.dart';
import '../../../commons/shadow.dart';
import '../../data/list_tile/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Android 开关。拖动时滑块和轨道随行程变色，不提前提交值。
/// 基础 [Switch] 负责表单与异步确认；等待成功前滑块回到原位。
class AndroidSwitch extends HookWidget {
  const AndroidSwitch({
    super.key,
    this.value,
    this.modelValue,
    this.onChanged,
    this.disabled = false,
    this.focusNode,
    this.style,
    this.themeData,
  }) : title = null,
       subtitle = null,
       assert(value == null || modelValue == null);

  final bool? value;
  final ValueNotifier<bool>? modelValue;

  /// 返回 Future 时先等待确认，失败时保留原值。
  final FutureOr<void> Function(bool)? onChanged;
  final bool disabled;
  final FocusNode? focusNode;
  final Style? style;
  final SwitchThemeData? themeData;

  /// 整行共用一个焦点和一次切换，横向拖动只从滑块区开始。
  const AndroidSwitch.tile({
    super.key,
    required String this.title,
    this.subtitle,
    this.value,
    this.modelValue,
    this.onChanged,
    this.disabled = false,
    this.focusNode,
    this.style,
    this.themeData,
  }) : assert(value == null || modelValue == null);

  final String? title, subtitle;

  @override
  Widget build(BuildContext context) {
    final link = useMemoized(LayerLink.new);
    final drag = useValueNotifier<double?>(null);
    final theme = Div.of(context);
    final m3 = context.useM3;
    final custom = theme.getVar<SwitchThemeData>(Tokens.switchControl)?.merge(themeData) ?? themeData;
    final tint = custom?.thumbStyle?.onSelected?.bgColor ?? (m3 ? theme.primary : theme.secondary);
    final local = style ?? custom?.style;
    final background = local?.bgColor ?? theme.currentBgColor;
    // 同色或低透明度的波纹仍需要可辨的反馈；不让透明度和波纹自身的 .16 相乘。
    final checkedInk = tint.a == 1 && tint != background ? tint : theme.currentColor;
    return Switch(
      value: value,
      modelValue: modelValue,
      onChanged: onChanged,
      disabled: disabled,
      focusNode: focusNode,
      drag: (
        extent: (size) => m3 ? _m3Travel(size) : _dragExtent(size, link),
        preview: (position) => drag.value = position,
      ),
      style: local,
      // 保留按下时的颜色；切换途中只跟随滑块位置，不把灰色余波突然染成紫色。
      itemBuilder: (item) => item.withRipple(
        follow: link,
        followSpread: m3 ? 4 : 12,
        clipBehavior: .none,
        opacity: m3 ? null : .16,
        hoverOpacity: custom?.thumbStyle?.boxShadow == null ? .08 : 0,
        color: item.selected ? checkedInk : null,
      ),
      labelBuilder: title == null
          ? null
          : (indicator) => AndroidListTile(title: title!, subtitle: subtitle, disabled: disabled, trailing: indicator),
      // 显式 style 会替换主题；只换底色时，滑块仍应在完整热区内居中。
      builder: (context, loading) => SizedBox(
        width: m3 ? 52 : 48,
        height: 48,
        child: Center(
          child: m3
              ? _m3Indicator(context, loading, link, drag, custom)
              : _indicator(context, loading, link, drag, custom, local),
        ),
      ),
    );
  }

  // 沿用 el 的几何：圆心停在轨道边缘。静止时只露出一个半径，34 是可见宽度，不是布局宽度。
  static const _trackWidth = 24.0;
  static const _thumbSize = 20.0;
  static const _indicatorWidth = _trackWidth + _thumbSize;

  // 热区可以大于轨道；窄父级会反过来挤压轨道。复用波纹的布局信息，起拖时只读一次。
  static double _dragExtent(Size size, LayerLink link) =>
      (size.width.clamp(0.0, _indicatorWidth) - (link.leaderSize?.width ?? _thumbSize)).clamp(0.0, _indicatorWidth);

  // 过宽的主题滑块不能占满整条轨道；按指示器高度限宽，窄容器再留出至少五分之一的行程。
  static BoxConstraints _thumbBounds(BoxConstraints box) {
    if (box.maxWidth >= 25 && box.maxHeight >= 20) return const BoxConstraints(maxWidth: 20, maxHeight: 20);
    final side = (box.maxWidth * .8).clamp(0.0, box.maxHeight);
    return BoxConstraints(maxWidth: side, maxHeight: side);
  }

  /// 拖动前只解析一次两个端点。轨道和滑块都由行程插值，不让 Div 再次叠加静态选中色。
  _SwitchFill _fill(BuildContext context, Style shape, Style? overrides, {required Color off, required Color on}) {
    if (overrides == null || disabled) return _SwitchFill(shape.merge(overrides), off, on);
    final colors = Style(
      bgColor: off,
      onSelected: .new(bgColor: on),
    ).merge(overrides);
    final normal = colors.resolveEnvironment(context);
    final checked = colors.resolveEnvironment(context, selected: true);
    final selected = Div.of(context).isSelected;
    final shell = (selected ? checked : normal).copyWith(
      bgColor: null,
      onSelected: null,
      onDark: null,
      xs: null,
      sm: null,
      md: null,
      lg: null,
      xl: null,
    );
    // M2 独立画布在 Div 下方，需要将透明度合入填色；M3 直接使用 Div 的整体透明度。
    final separatePaint = !context.useM3;
    Color tone(Style state) {
      final color = state.bgColor!;
      final opacity = separatePaint ? state.opacity : null;
      return opacity == null ? color : color.withValues(alpha: color.a * opacity.clamp(0.0, 1.0));
    }

    return _SwitchFill(shape.merge(shell), tone(normal), tone(checked));
  }
}

/// 两个版本共用已解析的端点颜色；M2 独立绘制投影，M3 在变径时同步更新底色。
class const _SwitchFill(final Style style, final Color off, final Color on) {}
