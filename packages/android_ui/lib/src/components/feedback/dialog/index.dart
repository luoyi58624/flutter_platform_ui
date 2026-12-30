import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Dialog;

import '../../../commons/contrast.dart';

part 'm2.dart';
part 'm3.dart';

/// 内置确认栏把上下各一部分留白用作点击区。自定义 footer 不受该布局约定影响。
class DialogActionBar extends PreferredSize {
  const DialogActionBar({super.key, required super.preferredSize, required super.child, required this.inset});

  /// 热区之外还需保留的单侧留白。
  final double inset;
}

/// Android 对话框面板。默认固定标题和操作区；可用高度不足时，长标题随正文滚动。
class const AndroidDialog({
  super.key,
  required final Object child,

  /// 文字标题按当前版本排版，自定义 Widget 自行决定标题布局。
  final Object? title,

  /// 自定义操作区，外层有 8 像素内边距。高度紧张时仅纵向减至 4。
  final Widget? footer,

  /// 面板样式，最后覆盖默认样式及祖先的 [Tokens.dialog]。
  final Style? style,

  /// 为 false 时阻止遮罩/返回键关闭；显式 Navigator.pop 仍然有效。
  final bool dismissible = true,
}) extends StatelessWidget {
  /// 展示任意内容，150ms 原位淡入淡出；默认居中，可指定四向停靠。
  ///
  /// 结果由 Navigator.pop 传递，遮罩/返回键关闭返回 null。
  /// 路由、主题捕获、焦点恢复和键盘避让复用基础 Dialog。
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    AxisDirection? placement,
    bool dismissible = true,
    Color? modalColor,
    bool ignoreModalPointer = false,
    bool useRootNavigator = false,
    String? barrierLabel,
    RouteSettings? settings,
  }) {
    final m3 = context.useM3;
    final scrim = modalColor ?? Color(m3 ? 0x52000000 : 0x99000000);
    return Dialog.show<T>(
      context,
      insetPadding: .all(m3 ? 24 : 10),
      builder: (context) => Div(
        // 路由遮罩位于页面和面板之间。只传递静止时的合成色，不重复绘制或逐帧重建正文。
        style: .new(
          maxWidth: m3 ? 560 : _width(context),
          vars: {Tokens.currentBgColor: Color.alphaBlend(scrim, Div.of(context).currentBgColor)},
        ),
        child: Builder(builder: builder),
      ),
      alignment: placement?.toAlignment ?? Alignment.center,
      dismissible: dismissible,
      modalColor: scrim,
      ignoreModalPointer: ignoreModalPointer,
      useRootNavigator: useRootNavigator,
      barrierLabel: barrierLabel,
      settings: settings,
    );
  }

  /// 旧版的横/竖屏宽度公式；路由仍会按安全区和键盘横向占用进一步限宽。
  static double _width(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return (size.width * (size.width > size.height ? .65 : .95) - 20).clamp(0.0, 560.0);
  }

  @override
  Widget build(BuildContext context) => context.useM3 ? _buildM3(context) : _buildM2(context);
}
