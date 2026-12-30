import 'dart:math' as math;

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Notice, NoticeController, OverlayTransition, Scaffold;

part 'm2.dart';
part 'm3.dart';

/// 不包含交互动作的 Material 胶囊轻提示。
class const AndroidToast({super.key, required final Object message, final Style? style}) extends StatelessWidget {
  /// 默认展示 2 秒并原位淡入淡出，完全穿透指针且不抢焦点。
  ///
  /// 新 Toast 替换旧 Toast，不关闭 Message；duration 为 0 时保留到主动关闭。
  /// 底部提示同时避开底栏、可操作消息、键盘和安全区；正文可多行但不承载操作按钮。
  static NoticeController show(
    BuildContext context,
    Object message, {
    Duration duration = const Duration(seconds: 2),
    Style? style,
    AlignmentGeometry? alignment,
    bool rootOverlay = true,
  }) => Notice.show(
    context,
    group: AndroidToast,
    duration: duration,
    rootOverlay: rootOverlay,
    ignorePointer: true,
    builder: (context, notice) {
      final media = MediaQuery.of(context);
      final padding = media.padding;
      final keyboard = media.viewInsets;
      final placement =
          (alignment ?? Div.of(context).getVar<AlignmentGeometry>(Tokens.toastAlignment) ?? Alignment.bottomCenter)
              .resolve(Directionality.of(context));
      final safeBottom = math.max(padding.bottom, keyboard.bottom);
      final content = Div(
        style: .new(alignment: placement),
        child: ExcludeFocus(
          child: OverlayTransition(
            duration: const .new(milliseconds: 150),
            builder: (context, animation) => FadeTransition(
              opacity: animation,
              child: AndroidToast(message: message, style: style),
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
      if (placement.y != 1) {
        return Padding(padding: safe, child: content);
      }
      final footer = Scaffold.footerHeightOf(notice.overlay);
      final messages = Notice.bottomHeightOf(notice.overlay);
      // 全部底部浮层使用同一基准线，不对键盘和底栏的实时高度再做一次补间。
      return ListenableBuilder(
        listenable: Listenable.merge([footer, messages]),
        builder: (context, child) => Padding(
          padding: safe.copyWith(bottom: math.max(footer.value, safeBottom)),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: messages.value),
            duration: const .new(milliseconds: 150),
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

  /// 只关闭当前 Overlay 中的 Toast，等待全部退场移除。
  static Future<void> closeAll(BuildContext context, {bool rootOverlay = true}) =>
      Notice.closeAll(context, group: AndroidToast, rootOverlay: rootOverlay);

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final surface = vars.getStyle(Tokens.toast, style)!.resolveEnvironment(context);
    final bg = surface.bgColor!;
    final background = Color.alphaBlend(bg, vars.currentBgColor);
    return Div(
      semantics: .new(container: true, properties: .new(liveRegion: true)),
      style: surface.copyWith(
        vars: {...?surface.vars, Tokens.currentBgColor: background, Tokens.currentColor: surface.color!},
      ),
      child: message,
    );
  }
}
