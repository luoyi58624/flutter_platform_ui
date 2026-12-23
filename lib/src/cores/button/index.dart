import 'package:flutter/services.dart' show KeyEvent, KeyRepeatEvent, LogicalKeyboardKey;

import '../../commons/models/menu.dart' show ElOption;
import '../../commons/theme.dart' show ElComponentVariant, ElThemeType;
import '../../commons/token.dart' show ElTokens;
import '../../components/index.dart' show ElComponentProvider;
import '../../official_widgets.dart';
import '../div/index.dart';
import '../icon/index.dart' show ElIcon;
import '../model_value/index.dart';
import '../progress/index.dart' show ElProgressView;
import 'style.dart';

export 'style.dart' show ElButtonStyle;

part 'button_group.dart';
part 'event.dart';
part 'icon_button.dart';

/// 支持前后缀和加载反馈的操作按钮。
class const ElButton({
  super.key,

  /// 按钮外观与内容间距，逐项覆盖品牌预设。
  final ElButtonStyle? style,

  /// 按钮事件。点击时先执行 onTap，未阻止默认行为时再执行 [onPressed]。
  final ElEvent? event,

  /// 按钮主题类型
  final ElThemeType? type,

  /// 留空由当前预设决定，通常采用 [ElComponentVariant.base]。
  final ElComponentVariant? variant,

  /// 胶囊圆角。
  final bool round = false,

  /// 禁用激活与焦点。
  final bool disabled = false,

  /// 由当前平台展示加载指示器，暂停激活并保留焦点。
  final bool loading = false,

  /// 块级按钮
  final bool block = false,

  /// 正文前的内容。支持图标、文本或自定义组件。
  final Object? leading,

  /// 正文后的内容，随文字方向与前缀一起排列。
  final Object? trailing,

  /// 向所在作用域登记自动聚焦，已有焦点时不抢焦点。
  final bool autofocus = false,

  /// 调用方持有的焦点节点。
  final FocusNode? focusNode,

  /// 指针、键盘或辅助技术激活回调。
  final VoidCallback? onPressed,

  /// 按钮正文。仅需图标时使用 ElIconButton。
  final Object? child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final preset = ElComponentProvider.of(context).buttonStyleBuilder?.call(context, this) ?? const ElButtonStyle();
    final face = _resolveStyle(
      preset.style ?? const ElStyle(),
      block: block,
      blockMinHeight: preset.blockMinHeight,
      round: round,
      style: style,
    );
    final view = _buttonSurface(
      style: face,
      disabled: disabled,
      loading: loading,
      focusNode: focusNode,
      autofocus: autofocus,
      event: event,
      onPressed: onPressed,
      child: Row(
        mainAxisSize: .min,
        spacing: style?.spacing ?? preset.spacing ?? 0,
        textDirection: face.direction,
        children: [
          if (loading) _progress(context, face) else if (leading != null) _content(leading!),
          // 切换加载指示器或增减前缀时保留正文状态。
          if (child != null) Flexible(key: const ValueKey(#buttonContent), child: _content(child!)),
          if (trailing != null) _content(trailing!),
        ],
      ),
    );
    return block ? view : _fitButton(view);
  }
}

/// 只设置布局缺省值。显式宽高可小于品牌最小尺寸，实例样式最后合并。
ElStyle _resolveStyle(
  ElStyle preset, {
  required bool block,
  double? blockMinHeight,
  bool round = false,
  ElButtonStyle? style,
}) {
  final local = style?.style;
  final face = preset.merge(local);
  final minHeight = block ? style?.blockMinHeight ?? local?.minHeight ?? blockMinHeight : null;
  return face.copyWith(
    minWidth: local?.width == null ? face.minWidth : local?.minWidth,
    minHeight: local?.height == null ? minHeight ?? face.minHeight : local?.minHeight,
    borderRadius: round && local?.borderRadius == null ? BorderRadius.circular(999) : face.borderRadius,
    alignment: face.alignment ?? Alignment.center,
    widthFactor: face.widthFactor ?? (block ? null : 1.0),
    heightFactor: face.heightFactor ?? 1.0,
    userSelect: face.userSelect ?? ElUserSelect.none,
  );
}

// 在紧约束下放松表面约束，保留可用宽度上限，长正文仍然可以收缩。
Widget _fitButton(Widget child) => ElView(
  style: const ElStyle(alignment: .center, widthFactor: 1, heightFactor: 1),
  child: child,
);

Widget _content(Object value) => switch (value) {
  IconData data => ElIcon(data),
  Widget child => child,
  _ => ElView(child: value),
};

Widget _progress(BuildContext context, ElStyle style) {
  final vars = ElView.maybeOf(context);
  final size = style.iconSize ?? style.fontSize ?? 16;
  return ElProgressView.circle(
    color:
        style.iconColor ??
        style.color ??
        vars?.getVar<Color>(ElTokens.currentColor) ??
        vars?.textStyle.color ??
        const Color(0xff000000),
    style: ElStyle(width: size, height: size),
  );
}
