import 'dart:math' as math;

import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Notice, NoticeController, OverlayTransition, Scaffold;
import 'package:flutter/semantics.dart' show SemanticsProperties;

import '../../theme.dart';
import 'message.dart' show MessageInsets;

/// 轻提示位置与胶囊样式。样式按字段合并，局部配置可只改一项。
@immutable
class M2ToastThemeData {
  const M2ToastThemeData({this.alignment, this.style});

  /// 默认底部居中，支持方向性对齐。
  final AlignmentGeometry? alignment;

  /// 默认 22 圆角、24/15 内边距、底部外边距 24。
  final Style? style;

  /// 非空位置覆盖，样式递归合并。
  M2ToastThemeData merge(M2ToastThemeData? other) => other == null
      ? this
      : M2ToastThemeData(alignment: other.alignment ?? alignment, style: style?.merge(other.style) ?? other.style);
}

/// 不包含交互动作的 Material 2 胶囊轻提示。
class const M2Toast({super.key, required final Object message, final Style? style, final M2ToastThemeData? themeData})
    extends StatelessWidget {
  /// 默认展示 2 秒并原位淡入淡出，完全穿透指针且不抢焦点。
  ///
  /// 新 Toast 替换旧 Toast，不关闭 Message；duration 为 0 时保留到主动关闭。
  /// 底部提示同时避开底栏、可操作消息、键盘和安全区；正文可多行但不承载操作按钮。
  static NoticeController show(
    BuildContext context,
    Object message, {
    Duration duration = const Duration(seconds: 2),
    Style? style,
    M2ToastThemeData? themeData,
    bool rootOverlay = true,
  }) => Notice.show(
    context,
    group: M2Toast,
    duration: duration,
    rootOverlay: rootOverlay,
    ignorePointer: true,
    builder: (context, notice) {
      final inherited = Div.maybeOf(context)?.getVar<Style>(M2Toast);
      final local = (inherited?.merge(style) ?? style)?.resolveEnvironment(context);
      final theme = _theme(context, local, themeData);
      final media = MediaQuery.of(context);
      final padding = media.padding;
      final keyboard = media.viewInsets;
      final alignment = theme.alignment ?? Alignment.bottomCenter;
      final safeBottom = math.max(padding.bottom, keyboard.bottom);
      final content = Div(
        style: .new(alignment: alignment.resolve(Directionality.of(context))),
        child: ExcludeFocus(
          child: OverlayTransition(
            duration: const Duration(milliseconds: 150),
            builder: (context, animation) => FadeTransition(
              opacity: animation,
              child: M2Toast(message: message, style: style, themeData: themeData),
            ),
          ),
        ),
      );
      final safe = EdgeInsets.fromLTRB(
        math.max(padding.left, keyboard.left) + 24,
        math.max(padding.top, keyboard.top),
        math.max(padding.right, keyboard.right) + 24,
        safeBottom,
      );
      if (alignment.resolve(Directionality.of(context)).y != 1) {
        return Padding(padding: safe, child: content);
      }
      final footer = Scaffold.footerHeightOf(notice.overlay);
      final messages = MessageInsets.of(notice.overlay);
      // 全部底部浮层使用同一基准线，不对键盘和底栏的实时高度再做一次补间。
      return ListenableBuilder(
        listenable: Listenable.merge([footer, messages]),
        builder: (context, child) => Padding(
          padding: safe.copyWith(bottom: math.max(footer.value, safeBottom)),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: messages.value),
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            builder: (_, offset, child) => Padding(
              padding: .only(bottom: offset),
              child: child,
            ),
            child: child,
          ),
        ),
        child: content,
      );
    },
  );

  /// 只关闭当前 Overlay 中的 M2 Toast，等待全部退场移除。
  static Future<void> closeAll(BuildContext context, {bool rootOverlay = true}) =>
      Notice.closeAll(context, group: M2Toast, rootOverlay: rootOverlay);

  static M2ToastThemeData _theme(BuildContext context, Style? style, M2ToastThemeData? themeData) => M2ToastThemeData()
      .merge(Div.maybeOf(context)?.getVar<M2ToastThemeData>(M2ToastThemeData))
      .merge(style?.resolveEnvironment(context).vars?[M2ToastThemeData] as M2ToastThemeData?)
      .merge(themeData);

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) {
    final vars = Div.of(context);
    final local = (vars.getVar<Style>(M2Toast)?.merge(style) ?? style)?.resolveEnvironment(context);
    final theme = _theme(context, local, themeData);
    final surface = Style(
      margin: .only(bottom: 24),
      padding: .symmetric(horizontal: 24, vertical: 15),
      borderRadius: .circular(22),
      // 深色页面上的白字透过浅色胶囊会与提示重叠。显式主题色仍由下方 merge 覆盖。
      bgColor: vars.isDark ? const Color(0xffeeeeee) : const Color(0xe6eeeeee),
      color: Color(0xde000000),
      iconColor: Color(0xde000000),
      fontSize: 14,
      lineHeight: 20 / 14,
      maxWidth: 560,
      widthFactor: 1,
      heightFactor: 1,
    ).merge(theme.style).merge(local).resolveEnvironment(context);
    final bg = surface.bgColor!;
    final background = Color.alphaBlend(bg, vars.currentBgColor);
    return Div(
      semantics: .new(container: true, properties: SemanticsProperties(liveRegion: true)),
      style: surface.copyWith(
        vars: {...?surface.vars, Tokens.currentBgColor: background, Tokens.currentColor: surface.color!},
      ),
      child: message,
    );
  });
}
