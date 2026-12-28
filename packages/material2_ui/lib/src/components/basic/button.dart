import 'package:material2_ui/src/core.dart';
import 'package:el_annotation/el_annotation.dart' show $absent, ElMergeModel, ElModelGenerator;

import '../../commons/contrast.dart';
import '../../commons/ripple.dart';
import '../../commons/shadow.dart';
import '../../theme.dart';

part 'button.g.dart';

/// Material 2 按钮。外观和波纹由本组件提供，交互、焦点与语义由 [Button] 处理。
class M2Button extends StatelessWidget {
  const M2Button({
    super.key,
    this.type,
    this.variant = .base,
    this.style,
    this.event,
    this.onTap,
    this.disabled = false,
    this.loading = false,
    this.block = false,
    this.minTapHeight,
    this.autofocus = false,
    this.focusNode,
    this.semanticLabel,
    this.child,
  }) : assert(minTapHeight == null || minTapHeight >= 0 && minTapHeight < double.infinity);

  /// 语义色，省略时根据当前容器的前景色和背景色配色。
  final ThemeType? type;

  /// 默认带投影，也可选择扁平、描边或文本按钮。
  final ComponentVariant variant;

  /// 在 Material 2 外观之后合并的局部样式。
  final Style? style;

  /// 其他事件及自定义键盘配置。
  final Event? event;

  /// 点击事件简写，若 [Event.onTap] 已设置则优先使用它。
  final EventHandler<TapEventDetails>? onTap;

  /// 禁用交互并使用禁用配色。
  final bool disabled;

  /// 保留原内容的布局和读屏名称，展示进度环并阻止重复激活。
  /// 圆环沿用禁用图标色，对合成底色不足 3:1 时才调整。通过 [style] 指定的
  /// onDisabled.iconColor 或 iconColor 原样保留。
  final bool loading;

  /// 默认占满可用宽度并使用块级按钮高度。
  final bool block;

  /// 扩大点击和读屏区域，不拉高背景与波纹。例如弹窗操作可取 48，保留 36 高的按钮外观。
  /// 默认随按钮自身高度；不会压低更大的主题或多行文字。
  final double? minTapHeight;

  /// 插入树时自动申请焦点。
  final bool autofocus;

  /// 由调用方管理的焦点节点。
  final FocusNode? focusNode;

  /// 无文字按钮的读屏名称。
  final String? semanticLabel;

  /// 支持文本、图标和自定义 Widget。
  final Object? child;

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, _buildButton);

  Widget _buildButton(BuildContext context) {
    final theme = M2ButtonThemeData.of(context, style?.vars);
    final (defaults, feedback) = _surface(context, theme);
    final surface = defaults.merge(style);
    final busy = loading ? _loadingColors(context, surface) : null;
    const spinnerSize = 23.0;
    final content = switch (child) {
      IconData icon => Icon(icon),
      Widget widget => widget,
      _ => Div(child: child),
    };
    return M2Ripple(
      event: event,
      disabled: disabled || loading,
      builder: (input, face) => _host(surface, input, face),
      child: M2RippleFace(
        waveColor: busy?.wave ?? feedback,
        child: Stack(
          alignment: .center,
          clipBehavior: .none,
          children: [
            Div(style: loading ? const .new(opacity: 0) : null, child: content),
            if (busy != null)
              Positioned(
                width: spinnerSize,
                height: spinnerSize,
                child: ExcludeSemantics(
                  child: Progress.circle(
                    strokeWidth: 2,
                    color: busy.ring,
                    style: const Style(width: spinnerSize, height: spinnerSize),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 只有这个 Button 接收输入并生成键盘与读屏动作。加高热区时内层只绘制按钮外观。
  Widget _host(Style surface, Event? input, Widget face) {
    final height = minTapHeight;
    return Button(
      event: input,
      onTap: onTap,
      disabled: disabled || loading,
      block: height == null && block,
      autofocus: autofocus,
      focusNode: focusNode,
      semanticLabel: semanticLabel,
      style: height == null
          ? surface
          : .new(
              minHeight: height,
              cursor: surface.cursor,
              userSelect: surface.userSelect,
              onDisabled: .new(cursor: surface.onDisabled?.cursor),
            ),
      child: height == null
          ? face
          : Builder(
              builder: (context) {
                final host = Div.of(context);
                // 只跟随热区的状态，避免内层 onFocusVisible 多出一个 Tab 停靠点。
                return Div(
                  disabled: disabled || loading,
                  style: surface
                      .copyWith(onHover: null, onFocus: null, onFocusVisible: null, onTap: null)
                      .merge(host.hasHover ? surface.onHover : null)
                      .merge(host.hasFocus ? surface.onFocus : null)
                      .merge(host.hasFocusVisible ? surface.onFocusVisible : null)
                      .merge(host.hasTap ? surface.onTap : null),
                  child: face,
                );
              },
            ),
    );
  }

  /// 加载中仍需识别进度。只调整圆环，不改变禁用文字、图标或普通按钮的热路径。
  ({Color ring, Color wave}) _loadingColors(BuildContext context, Style surface) {
    final custom = style?.resolveEnvironment(context, disabled: true).iconColor;
    final disabled = surface.resolveEnvironment(context, disabled: true);
    final bg = Color.alphaBlend(disabled.bgColor!, Div.of(context).currentBgColor);
    return M2Contrast.loadingColors(disabled.iconColor!, bg, explicit: custom);
  }

  /// 组合 Material 2 的尺寸、变体与状态样式，布局模式由 Button 决定。
  (Style, Color?) _surface(BuildContext context, M2ButtonThemeData theme) {
    final vars = Div.of(context);
    final raised = variant == .base;
    final text = variant == .text;
    final outlined = variant == .outline;
    final filled = raised || variant == .flat;
    final type = this.type;
    final brand = type == null ? vars.currentColor : vars.getThemeColor(type);
    const transparent = Color(0x00000000);
    final bg = vars.currentBgColor;
    final background =
        style?.bgColor ?? (filled ? (type == null ? bg.deepen(theme.bgColorScale!) : brand) : transparent);
    final surface = Color.alphaBlend(background, bg);
    final luminance = surface.computeLuminance();
    final lightSurface = M2Contrast.prefersBlack(luminance);
    final contrast = lightSurface ? vars.black : vars.white;
    var foreground =
        style?.color ??
        (filled && type != null
            ? contrast
            : M2Contrast.readableInk(brand, surface, luminance: luminance, contrast: contrast));
    // 仅保护默认的文字与描边按钮。显式交互态继续按调用方指定的颜色绘制波纹。
    final protect =
        !filled &&
        style?.color == null &&
        style?.iconColor == null &&
        style?.vars?[Tokens.currentColor] == null &&
        style?.onHover == null &&
        style?.onFocus == null &&
        style?.onFocusVisible == null &&
        style?.onTap == null;
    var tint = protect ? brand : foreground;
    if (protect) {
      // 当主色与底色相同或几近透明时，叠再深也没有反馈。仅这种情况借用已校正的文字色。
      if (foreground != brand &&
          !M2Contrast.isReadable(Color.alphaBlend(brand, surface).computeLuminance(), luminance, minimum: 1.5)) {
        tint = foreground;
      }
      // 旧版按压 25% 叠加悬停 4% 后为 28%。文字画在波纹之上，校正文字不应冲淡整片波纹。
      final peak = Color.alphaBlend(tint.withValues(alpha: tint.a * .28), surface);
      final peakLuminance = peak.computeLuminance();
      if (lightSurface != M2Contrast.prefersBlack(peakLuminance)) {
        tint = lightSurface ? vars.white : vars.black;
      } else if (!M2Contrast.isReadable(
        Color.alphaBlend(foreground, peak).computeLuminance(),
        peakLuminance,
        minimum: 4.55,
      )) {
        foreground = M2Contrast.readableInk(
          Color.lerp(foreground, contrast, .04)!,
          peak,
          luminance: peakLuminance,
          contrast: contrast,
          minimum: 4.55,
        );
      }
    }
    var hover = Color.alphaBlend(tint.withValues(alpha: tint.a * .04), background);
    // 临界色上的常规悬停会把文字与表面拉近。必要时改向背离文字的一侧着色。
    if (!protect &&
        style?.onHover?.bgColor == null &&
        !M2Contrast.isReadable(foreground.computeLuminance(), Color.alphaBlend(hover, bg).computeLuminance())) {
      hover = Color.alphaBlend((lightSurface ? vars.white : vars.black).withValues(alpha: .04), background);
    }
    final disabledBackground = bg.deepen(theme.disabledBgColorScale!);
    final disabledColor = bg.deepen(theme.disabledColorScale!);
    final disabledForeground = text ? disabledColor.withValues(alpha: .5) : disabledColor;

    final disabledStyle = Style(
      opacity: loading ? style?.opacity ?? 1 : 1,
      cursor: loading ? SystemMouseCursors.basic : SystemMouseCursors.forbidden,
      color: disabledForeground,
      iconColor: disabledForeground,
      vars: {Tokens.currentColor: disabledForeground},
      bgColor: text ? transparent : disabledBackground,
      // 空列表清除基础阴影，null 会保留基础样式。
      boxShadow: const [],
      border: outlined ? Border.all(borderWidth: theme.borderWidth, borderColor: disabledBackground) : null,
    );
    final defaults = Style(
      // 分离热区时由内层外观决定宽度；显式尺寸仍由调用方覆盖。
      width: minTapHeight != null && block ? '100%' : null,
      alignment: minTapHeight == null ? null : .center,
      widthFactor: minTapHeight != null && !block ? 1 : null,
      heightFactor: minTapHeight == null ? null : 1,
      clipBehavior: .antiAlias,
      minHeight: style?.height != null
          ? null
          : block
          ? theme.blockHeight
          : theme.height,
      minWidth: style?.width == null ? 64 : null,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      borderRadius: .circular(theme.rounded!),
      fontSize: theme.fontSize,
      fontWeight: .w500,
      iconSize: theme.iconSize,
      userSelect: .none,
      boxShadow: raised ? M2Shadow.button : const [],
      color: foreground,
      iconColor: foreground,
      vars: {Tokens.currentColor: foreground},
      bgColor: background,
      border: outlined
          ? Border.all(borderWidth: theme.borderWidth, borderColor: theme.borderColor ?? foreground)
          : null,
      cursor: SystemMouseCursors.click,
      onHover: Style(bgColor: hover, boxShadow: raised ? M2Shadow.buttonHover : null),
      onTap: raised ? const Style(boxShadow: M2Shadow.buttonPressed) : null,
      onDisabled: disabledStyle,
      onFocusVisible: Style(
        boxShadow: raised ? M2Shadow.buttonHover : null,
        outline: Outline(outlineColor: filled ? brand : foreground, outlineWidth: 2, outlineOffset: 1),
      ),
      // 圆环出现时同步切换底色，避免明暗底色过渡中间帧与圆环同色。按压波纹独立淡出。
      transition: loading ? const [] : const [.all()],
    );
    return (defaults, protect ? tint : null);
  }
}

/// Material 2 按钮主题。以 [M2ButtonThemeData] 为键存入 `Style.vars`，未声明的字段沿用上层配置。
@ElModelGenerator.copy()
@immutable
class M2ButtonThemeData with _$M2ButtonThemeData {
  /// 浅色背景上的按钮默认样式。
  static const theme = M2ButtonThemeData._defaults(
    bgColorScale: 6.67,
    disabledBgColorScale: 12,
    disabledColorScale: 35,
  );

  /// 深色背景沿用相同尺寸，按当前底色提亮。
  static const darkTheme = M2ButtonThemeData._defaults(
    bgColorScale: 13,
    disabledBgColorScale: 10,
    disabledColorScale: 46.27,
  );

  const M2ButtonThemeData({
    this.height,
    this.blockHeight,
    this.rounded,
    this.fontSize,
    this.iconSize,
    this.borderWidth,
    this.borderColor,
    this.bgColorScale,
    this.disabledBgColorScale,
    this.disabledColorScale,
  });

  const M2ButtonThemeData._defaults({
    required double bgColorScale,
    required double disabledBgColorScale,
    required double disabledColorScale,
  }) : this(
         height: 36,
         blockHeight: 44,
         rounded: 6,
         fontSize: 14,
         iconSize: 16,
         borderWidth: 1,
         bgColorScale: bgColorScale,
         disabledBgColorScale: disabledBgColorScale,
         disabledColorScale: disabledColorScale,
       );

  /// 合并当前明暗主题、上层配置和组件自身的样式变量。
  static M2ButtonThemeData of(BuildContext context, [Map<Object, Object>? vars]) {
    final scope = Div.maybeOf(context);
    final defaults = ThemeModeProvider.isDark(context) ? darkTheme : theme;
    final inherited = scope?.getVar<M2ButtonThemeData>(M2ButtonThemeData);
    return defaults.merge(inherited).merge(vars?[M2ButtonThemeData] as M2ButtonThemeData?);
  }

  /// 普通按钮的最小高度，默认 36。
  final double? height;

  /// 块级按钮的最小高度，默认 44。
  final double? blockHeight;

  /// 按钮圆角半径，单位为逻辑像素。设为 0 时使用直角。
  final double? rounded;

  /// 按钮文字大小，默认 14。
  final double? fontSize;

  /// 按钮内的图标尺寸，默认 16。
  final double? iconSize;

  /// 描边按钮的边框宽度。设为 0 隐藏边框。
  final double? borderWidth;

  /// 描边颜色，省略时跟随按钮文字色。
  final Color? borderColor;

  /// 默认实心按钮相对当前背景色的加深百分比，支持小数。
  final double? bgColorScale;

  /// 禁用按钮底色和描边相对当前背景色的加深百分比。
  final double? disabledBgColorScale;

  /// 禁用文字与图标相对当前背景色的加深百分比。
  final double? disabledColorScale;
}
