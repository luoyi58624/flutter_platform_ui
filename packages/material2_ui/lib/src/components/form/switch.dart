import 'dart:async';

import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show LoadingWidget, Switch;
import 'package:flutter/widgets.dart' show AnimatedAlign, BoxDecoration, BoxShape, DecoratedBox;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized, useValueNotifier;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../commons/contrast.dart';
import '../../commons/ripple.dart';
import '../../commons/shadow.dart';
import '../../theme.dart';
import '../data/list_tile.dart';

/// 开关轨道与滑块的独立样式，支持 onSelected、onDisabled 等状态。
@immutable
class M2SwitchThemeData {
  const M2SwitchThemeData({this.trackStyle, this.thumbStyle});

  /// 轨道的颜色、圆角和过渡，outline 可覆盖键盘焦点轮廓。
  final Style? trackStyle;

  /// 滑块的颜色、阴影和轮廓，iconColor 控制异步加载图标。
  final Style? thumbStyle;

  /// 按字段合并；未声明的字段保留原样。
  M2SwitchThemeData merge(M2SwitchThemeData? other) => other == null
      ? this
      : M2SwitchThemeData(
          trackStyle: trackStyle?.merge(other.trackStyle) ?? other.trackStyle,
          thumbStyle: thumbStyle?.merge(other.thumbStyle) ?? other.thumbStyle,
        );
}

/// Material 2 开关。基础 [Switch] 负责表单与异步确认；等待成功前滑块保留原位。
class M2Switch extends HookWidget {
  const M2Switch({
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

  /// 整行开关。标题、说明和滑块共用一个焦点和一次切换，横向拖动只从滑块区开始。
  /// 放在有宽度约束的容器中；需要独立操作的标题或按钮时改用 M2ListTile 和普通开关。
  const M2Switch.tile({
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

  /// 整行模式的主标题。独立开关为 null。
  final String? title;

  /// 整行模式的补充说明，可随剩余宽度换行。
  final String? subtitle;

  /// 初始值；父级传入不同值时同步更新。
  final bool? value;

  /// 双向模型，由调用方释放，与 value 二选一。
  final ValueNotifier<bool>? modelValue;

  /// 返回 Future 时先等待确认，失败保留原值；不在样式层重复处理生命周期。
  final FutureOr<void> Function(bool)? onChanged;

  /// 禁止操作和聚焦。
  final bool disabled;

  /// 调用方持有的焦点，异步等待时保留。
  final FocusNode? focusNode;

  /// 热区样式，默认至少 48×48。
  final Style? style;

  /// 局部轨道与滑块样式，优先于祖先 M2SwitchThemeData 变量。
  final M2SwitchThemeData? themeData;

  @override
  Widget build(BuildContext context) {
    final link = useMemoized(LayerLink.new);
    final drag = useValueNotifier<double?>(null);
    return M2Theme.withDefaults(context, (context) {
      final theme = Div.of(context);
      final tint = theme.secondary;
      final local = theme.getVar<Style>(M2Switch)?.merge(style) ?? style;
      final background = local?.bgColor ?? theme.currentBgColor;
      // 同色或低透明度的波纹仍需要可辨的反馈；不让透明度和波纹自身的 .16 相乘。
      final wave = tint.a == 1 && tint != background
          ? tint
          : M2Contrast.prefersBlack(background.computeLuminance())
          ? theme.black
          : theme.white;
      return Switch(
        value: value,
        modelValue: modelValue,
        onChanged: onChanged,
        disabled: disabled,
        focusNode: focusNode,
        drag: (extent: (size) => _dragExtent(size, link), preview: (position) => drag.value = position),
        style: Style(
          minWidth: 48,
          minHeight: 48,
          widthFactor: 1,
          heightFactor: 1,
          alignment: .center,
          clipBehavior: .none,
          cursor: disabled ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
        ).merge(local),
        itemBuilder: (item) =>
            item.withRipple(follow: link, followSpread: 12, opacity: .16, color: wave, followColor: true),
        labelBuilder: title == null
            ? null
            : (indicator) => M2ListTile(title: title!, subtitle: subtitle, disabled: disabled, trailing: indicator),
        builder: (context, loading) {
          final indicator = _indicator(context, loading, link, drag);
          return title == null ? indicator : SizedBox.square(dimension: 48, child: Center(child: indicator));
        },
      );
    });
  }

  // 视觉宽度包括 20 的圆形滑块和 14 的中心行程，与 48 的点击热区、44 的状态层各自独立。
  static const _indicatorWidth = 34.0;

  // 热区可以大于轨道；窄父级会反过来挤压轨道。复用波纹的布局信息，起拖时只读一次。
  static double _dragExtent(Size size, LayerLink link) =>
      (size.width.clamp(0.0, _indicatorWidth) - (link.leaderSize?.width ?? 20)).clamp(0.0, _indicatorWidth);

  // 过宽的主题滑块不能占满整条轨道；按指示器高度限宽，窄容器再留出至少五分之一的行程。
  static BoxConstraints _thumbBounds(BoxConstraints box) {
    if (box.maxWidth >= 25 && box.maxHeight >= 20) return const BoxConstraints(maxWidth: 20, maxHeight: 20);
    final side = (box.maxWidth * .8).clamp(0.0, box.maxHeight);
    return BoxConstraints(maxWidth: side, maxHeight: side);
  }

  /// 轨道默认 28×14，圆头与滑块同心，两端各内收 3，避免选中时露出另一截轨道。
  Widget _indicator(BuildContext context, bool loading, LayerLink link, ValueNotifier<double?> drag) {
    final theme = Div.of(context);
    final ink = theme.currentColor;
    final selected = theme.isSelected;
    final local = theme.getVar<Style>(M2Switch)?.merge(style) ?? style;
    final bg = local?.resolveEnvironment(context, selected: selected, disabled: disabled).bgColor;
    final surface = bg == null ? theme.currentBgColor : Color.alphaBlend(bg, theme.currentBgColor);
    final luminance = surface.computeLuminance();
    final light = M2Contrast.prefersBlack(luminance);
    final muted = light ? theme.black : theme.white;
    // 只在主题或状态变化时计算。滑块跨过轨道和卡面两种底色，半透明强调色须先合成实色。
    Color readable(Color color, double minimum) =>
        M2Contrast.readableInk(color, surface, luminance: luminance, minimum: minimum);
    final accent = theme.secondary;
    final active = Color.alphaBlend(readable(surface == accent ? ink : accent, 4.5), surface);
    final focus = !disabled && theme.hasFocusVisible;
    final config = M2SwitchThemeData(
      trackStyle: Style(
        bgColor: readable(ink.withValues(alpha: .32), 3.1),
        onSelected: Style(bgColor: readable(active.withValues(alpha: .54), 3.1)),
        onDisabled: Style(bgColor: muted.withValues(alpha: .16)),
        outline: focus ? Outline(outlineColor: active, outlineWidth: 2, outlineOffset: 6) : null,
      ),
      thumbStyle: Style(
        bgColor: light ? const Color(0xfffafafa) : readable(const Color(0xffbdbdbd), 4.5),
        onSelected: Style(bgColor: active),
        onDisabled: Style(bgColor: Color.alphaBlend(muted.withValues(alpha: .34), surface)),
        // 保留浅色凸起滑块。关闭时内描边，开启时用卡面色隔开同色系轨道；均不占用布局空间。
        outline: disabled
            ? null
            : selected
            ? Outline(outlineColor: surface, outlineWidth: 1.25)
            : const Outline(outlineColor: Color(0xb3000000), outlineWidth: 1.25, align: .inside),
      ),
    ).merge(theme.getVar<M2SwitchThemeData>(M2SwitchThemeData)).merge(themeData);
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = reducedMotion ? Duration.zero : const Duration(milliseconds: 250);
    final halo = disabled || loading
        ? 0.0
        : focus
        ? .16
        : theme.hasHover
        ? .08
        : 0.0;
    // 进入拖动后点击波纹会被取消，仍要有明确的按住反馈。
    final held = BoxDecoration(
      shape: BoxShape.circle,
      boxShadow: [BoxShadow(color: active.withValues(alpha: .16), spreadRadius: 12)],
    );
    return SizedBox(
      width: _indicatorWidth,
      height: 20,
      child: Stack(
        clipBehavior: .none,
        children: [
          Positioned(
            left: 3,
            right: 3,
            top: 3,
            height: 14,
            child: Div(
              selected: selected,
              disabled: disabled,
              style: Style(
                borderRadius: .circular(7),
                transition: [Transition.field(.bgColor, duration)],
              ).merge(config.trackStyle),
            ),
          ),
          Positioned.fill(
            // 手指移动只更新对齐位置；轨道、滑块、表单和读屏值不参与逐帧重建。
            child: ValueListenableBuilder<double?>(
              valueListenable: drag,
              builder: (_, position, child) => AnimatedAlign(
                duration: position != null ? Duration.zero : duration,
                curve: Curves.easeInOutSine,
                alignment: AlignmentDirectional((position ?? (selected ? 1.0 : 0.0)) * 2 - 1, 0),
                child: DecoratedBox(decoration: position == null ? const BoxDecoration() : held, child: child),
              ),
              child: ConstraintsTransformBox(
                constraintsTransform: _thumbBounds,
                child: CompositedTransformTarget(
                  link: link,
                  child: Div(
                    selected: selected,
                    disabled: disabled,
                    style: Style(
                      width: 20,
                      height: 20,
                      alignment: .center,
                      borderRadius: .circular(10),
                      iconColor: loading ? _loadingInk(context, config.thumbStyle!, surface, selected, disabled) : null,
                      boxShadow: [
                        if (halo > 0) BoxShadow(color: active.withValues(alpha: halo), spreadRadius: 12),
                        ...M2Shadow.thumb,
                      ],
                      transition: [Transition.field(.bgColor, duration)],
                    ).merge(config.thumbStyle),
                    child: loading
                        ? LoadingWidget(
                            child: Div(style: Style(iconSize: 16), child: Icons.refresh),
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 只在等待期间读取最终状态色。显式的 iconColor 仍由滑块样式覆盖。
  static Color _loadingInk(BuildContext context, Style thumb, Color surface, bool selected, bool disabled) {
    final bg = thumb.resolveEnvironment(context, selected: selected, disabled: disabled).bgColor!;
    return M2Contrast.prefersBlack(Color.alphaBlend(bg, surface).computeLuminance())
        ? const Color(0xff000000)
        : const Color(0xffffffff);
  }
}
