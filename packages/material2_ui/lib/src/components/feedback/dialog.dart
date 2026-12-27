import 'dart:math' as math;

import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Dialog;
import 'package:flutter/widgets.dart' as flutter show ConstrainedBox, SingleChildScrollView, TextPainter;

import '../../commons/contrast.dart';
import '../../commons/shadow.dart';
import '../../theme.dart';

/// 内置确认栏把上下各一部分留白用作点击区。自定义 footer 不受该布局约定影响。
class DialogActionBar extends PreferredSize {
  const DialogActionBar({super.key, required super.preferredSize, required super.child, required this.inset});

  /// 热区之外还需保留的单侧留白。
  final double inset;
}

/// 对话框的底色、正文色、圆角和海拔；非空字段覆盖祖先配置。
@immutable
class M2DialogThemeData {
  const M2DialogThemeData({this.rounded, this.bgColor, this.color, this.elevation})
    : assert(rounded == null || rounded >= 0 && rounded < double.infinity),
      assert(elevation == null || elevation >= 0 && elevation < double.infinity);

  /// 面板圆角，默认 4。
  final double? rounded;

  /// 默认使用卡片色，允许半透明背景。
  final Color? bgColor;

  /// 正文及前景色，默认按实际合成底色选择。
  final Color? color;

  /// 投影海拔，默认 24，0 明确移除阴影。
  final double? elevation;

  /// 只合并有值字段，保留上层未覆盖的配置。
  M2DialogThemeData merge(M2DialogThemeData? other) => other == null
      ? this
      : M2DialogThemeData(
          rounded: other.rounded ?? rounded,
          bgColor: other.bgColor ?? bgColor,
          color: other.color ?? color,
          elevation: other.elevation ?? elevation,
        );
}

/// Material 2 对话框面板。默认固定标题和操作区；可用高度不足时，长标题随正文滚动。
class const M2Dialog({
  super.key,
  required final Object child,

  /// 文字标题使用 20 号中等字重、24/18 内边距；自定义 Widget 自行决定标题布局。
  final Object? title,

  /// 自定义操作区，外层有 8 像素内边距。高度紧张时仅纵向减至 4。
  final Widget? footer,

  /// 面板样式，最后覆盖默认样式及祖先以 M2Dialog 为键提供的 Style。
  final Style? style,

  /// 实例主题，优先于样式变量和祖先主题。
  final M2DialogThemeData? themeData,

  /// 为 false 时阻止遮罩/返回键关闭；显式 Navigator.pop 仍然有效。
  final bool dismissible = true,
}) extends StatelessWidget {
  static const _titleSize = 20.0;
  static const _titleHeight = 1.4;

  /// 展示任意内容，150ms 原位淡入淡出；默认居中，可指定四向停靠。
  ///
  /// 结果由 Navigator.pop 传递，遮罩/返回键关闭返回 null。
  /// 路由、主题捕获、焦点恢复和键盘避让复用基础 Dialog。
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    AxisDirection? placement,
    bool dismissible = true,
    Color modalColor = const Color(0x99000000),
    bool ignoreModalPointer = false,
    bool useRootNavigator = false,
    String? barrierLabel,
    RouteSettings? settings,
  }) => Dialog.show<T>(
    context,
    builder: (context) => Div(
      // 路由遮罩位于页面和面板之间。只传递静止时的合成色，不重复绘制或逐帧重建正文。
      style: Style(
        maxWidth: _width(context),
        vars: {Tokens.currentBgColor: Color.alphaBlend(modalColor, Div.of(context).currentBgColor)},
      ),
      child: Builder(builder: builder),
    ),
    alignment: placement?.toAlignment ?? Alignment.center,
    dismissible: dismissible,
    modalColor: modalColor,
    ignoreModalPointer: ignoreModalPointer,
    useRootNavigator: useRootNavigator,
    barrierLabel: barrierLabel,
    settings: settings,
  );

  /// 旧版的横/竖屏宽度公式；路由仍会按安全区和键盘横向占用进一步限宽。
  static double _width(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return (size.width * (size.width > size.height ? .65 : .95) - 20).clamp(0.0, 560.0);
  }

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, _buildPanel);

  Widget _buildPanel(BuildContext context) {
    final vars = Div.of(context);
    final local = (vars.getVar<Style>(M2Dialog)?.merge(style) ?? style)?.resolveEnvironment(context);
    final theme = M2DialogThemeData(rounded: 4, elevation: 24)
        .merge(vars.getVar<M2DialogThemeData>(M2DialogThemeData))
        .merge(local?.vars?[M2DialogThemeData] as M2DialogThemeData?)
        .merge(themeData);
    final bg = local?.bgColor ?? theme.bgColor ?? vars.cardColor;
    final background = Color.alphaBlend(bg, vars.currentBgColor);
    final explicit = local?.color ?? theme.color;
    final luminance = background.computeLuminance();
    final ink = explicit ?? (M2Contrast.prefersBlack(luminance) ? vars.black : vars.white);
    final bodyInk =
        explicit ?? M2Contrast.readableInk(ink.withValues(alpha: .60), background, luminance: luminance, contrast: ink);
    final padding = EdgeInsets.fromLTRB(24, title == null ? 18 : 8, 24, footer == null ? 18 : 0);
    final bodyStyle = Style(minHeight: 48, fontSize: 14, lineHeight: 20 / 14, color: bodyInk);
    final scaler = MediaQuery.textScalerOf(context);
    final field = math.max(56.0, scaler.scale(24) + 20);
    final titleLine = scaler.scale(_titleSize) * _titleHeight + 18;

    Widget scrollBody(Scroll body) {
      final line = MediaQuery.textScalerOf(context).scale(16);
      return Div(
        style: bodyStyle,
        child: Focus(
          canRequestFocus: false,
          includeSemantics: false,
          onFocusChange: _bodyFocus,
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (change) => _revealFocus(body, change, line),
            child: body,
          ),
        ),
      );
    }

    // 先扣除操作区，再判断标题能否固定。键盘挤压时把长标题并入正文滚动；
    // 正文始终在同一个 Scroll 下，不能在键盘进退时重新挂载输入框。
    Widget content(BuildContext context, BoxConstraints box, double minimum) {
      final label = title;
      final inline = label is String && child is! Scroll && !_fitsTitle(context, label, box, field);
      final heading = label is Widget
          ? label
          : Div(
              semantics: Semantics(header: true),
              style: Style(
                padding: inline ? .only(bottom: 8) : .fromLTRB(24, 18, 24, 0),
                fontSize: _titleSize,
                fontWeight: .w500,
                lineHeight: _titleHeight,
                color: ink,
              ),
              child: label,
            );
      final body = child is Scroll
          ? child as Scroll
          : Scroll.single(
              primary: false,
              padding: inline ? padding.copyWith(top: 18) : padding,
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .stretch,
                children: [
                  if (inline) heading,
                  // 插入同类型的标题 Div 时，避免把编辑器原先的 Element 用作标题。
                  Div(key: const ValueKey('dialog-body'), child: child),
                ],
              ),
            );
      return Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          if (label != null && !inline)
            if (label is String && child is! Scroll)
              heading
            else
              _bounded(heading, math.min(box.maxHeight * .55, box.maxHeight - minimum)),
          Flexible(child: scrollBody(body)),
        ],
      );
    }

    return PopScope<Object?>(
      canPop: dismissible,
      child: Div(
        style: Style(
          width: '100%',
          maxWidth: 560,
          bgColor: bg,
          color: ink,
          iconColor: ink,
          vars: {Tokens.currentColor: ink, Tokens.currentBgColor: background},
          boxShadow: M2Shadow.elevation(theme.elevation!),
          borderRadius: local?.clipPath == null ? .circular(theme.rounded!) : null,
          clipBehavior: .antiAlias,
        ).merge(local),
        child: LayoutBuilder(
          builder: (context, box) {
            // 自带 Scroll 的正文不能搬到标题滚动区。即使在横屏键盘上方，也给它保留一行完整的编辑空间。
            final fixed = title != null && (title is! String || child is Scroll);
            final inset = switch (footer) {
              DialogActionBar(:final inset) => inset,
              _ => box.maxHeight < 176 ? 4.0 : 8.0,
            };
            final base = footer == null ? 0.0 : 56.0;
            final shortTitle = fixed && box.maxHeight < field + titleLine + base;
            final minimum = shortTitle ? math.max(field, box.maxHeight - base) : field;
            final reserve = minimum + (fixed ? titleLine : 0);
            final framed = fixed || (footer != null && child is! Scroll);
            // 两倍字时操作文案可能是两行。多留的空间只是上限，单行按钮不占用多余高度。
            final action = footer is PreferredSizeWidget
                ? math.max(base, (footer as PreferredSizeWidget).preferredSize.height + 8)
                : base;
            final height = framed ? math.max(box.maxHeight, reserve + action) : box.maxHeight;
            final panel = Column(
              mainAxisSize: .min,
              crossAxisAlignment: .stretch,
              children: [
                Flexible(
                  child: flutter.ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: height > box.maxHeight ? math.max(reserve, box.maxHeight - base) : height,
                    ),
                    child: title == null && child is Scroll
                        ? scrollBody(child as Scroll)
                        : LayoutBuilder(builder: (context, box) => content(context, box, minimum)),
                  ),
                ),
                if (footer != null)
                  _bounded(
                    Padding(
                      // 一个操作区和两行输入框都放不下时，让出纵向空间，不缩小按钮。
                      padding: .symmetric(horizontal: 8, vertical: inset),
                      child: footer!,
                    ),
                    math.min(height * .7, math.max(base, height - reserve)),
                    end: true,
                  ),
              ],
            );
            if (!framed) return panel;
            // 一行字段加一个真实操作热区仍放不下时，允许整体短距离滚动。
            return _bounded(
              flutter.ConstrainedBox(
                constraints: BoxConstraints(maxHeight: height),
                child: panel,
              ),
              box.maxHeight,
              end: fixed,
            );
          },
        ),
      ),
    );
  }

  /// 子路由打开期间，旋转或软键盘可能已使原字段移出正文。焦点回到正文时，
  /// 视口未必再次变动；等焦点落定后只显露实际接焦控件，不主动请求焦点。
  static void _bodyFocus(bool focused) {
    if (!focused) return;
    final target = FocusManager.instance.primaryFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = target?.context;
      if (context != null && context.mounted && target!.hasPrimaryFocus) {
        context.findRenderObject()?.showOnScreen();
      }
    });
  }

  /// 旋转时键盘可能变矮，正文视口却缩得更多。仅在布局改变后显露本层焦点，
  /// 不监听普通滚动，也不干涉其他对话框和内层滚动容器。
  static bool _revealFocus(Scroll body, ScrollMetricsNotification change, double line) {
    final metrics = change.metrics;
    if (change.depth != 0 || metrics.maxScrollExtent <= 0 || metrics.axis != .vertical) return false;
    final target = FocusManager.instance.primaryFocus?.context;
    if (target == null || !target.mounted || target.findAncestorWidgetOfExactType<Scroll>() != body) return false;
    final render = target.findRenderObject();
    if (render == null || !render.attached) return false;
    // 焦点本身优先；余量先让给选区手柄或一行字段错误，再显露上方的标签。
    final rect = render.paintBounds;
    final room = metrics.viewportDimension - rect.height;
    final below = room > 0 && room < line + 8 ? room / 2 : room.clamp(0.0, line + 8);
    final above = (room - below).clamp(0.0, line * 2);
    render.showOnScreen(rect: Rect.fromLTRB(rect.left, rect.top - above, rect.right, rect.bottom + below));
    return false;
  }

  /// 仅在标题可能占满剩余空间时排版测量，给正文留出一行输入框及顶部留白。
  static bool _fitsTitle(BuildContext context, String label, BoxConstraints box, double field) {
    final room = box.maxHeight - field - 8 - 18;
    if (room <= 0) return false;
    final scaler = MediaQuery.textScalerOf(context);
    if (room >= label.length * scaler.scale(_titleSize) * _titleHeight) return true;
    final painter = flutter.TextPainter(
      text: TextSpan(
        text: label,
        style: Div.of(context).textStyle.copyWith(fontSize: _titleSize, fontWeight: .w500, height: _titleHeight),
      ),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout(maxWidth: (box.maxWidth - 48).clamp(0.0, double.infinity));
    final fits = painter.height <= room;
    painter.dispose();
    return fits;
  }

  /// 操作按钮换行或自定义标题过大时允许局部滚动，不能让它们挤掉整个正文。
  static Widget _bounded(Widget content, double height, {bool end = false}) => flutter.ConstrainedBox(
    constraints: BoxConstraints(maxHeight: height),
    child: NotificationListener<ScrollMetricsNotification>(
      onNotification: (event) {
        if (event.depth != 0 || event.metrics.maxScrollExtent <= 0) return false;
        final target = FocusManager.instance.primaryFocus?.context;
        if (target != null && target.mounted && Scrollable.maybeOf(target)?.notificationContext == event.context) {
          final render = target.findRenderObject();
          if (render != null && render.attached) render.showOnScreen(rect: render.paintBounds.inflate(3));
        }
        return false;
      },
      child: flutter.SingleChildScrollView(primary: false, reverse: end, child: content),
    ),
  );
}
