import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show ButtonState;

import '../../../commons/contrast.dart';
import '../../../commons/ripple/index.dart';
import '../../../commons/shadow.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 按钮。版本、配色和控件声明均在当前挂载点读取。
class AndroidButtonState extends ButtonState {
  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final m3 = context.useM3;
    final surface = m3 ? _m3Surface(context) : _m2Surface(context);
    return base
        .copyWith(
          clipBehavior: Clip.antiAlias,
          padding: base.padding ?? EdgeInsets.symmetric(horizontal: m3 ? (widget.variant == .text ? 12 : 24) : 16),
          iconSize: base.iconSize ?? 16,
        )
        .merge(surface);
  }

  @override
  Object? buildChild() {
    final value = widget.child;
    return Div(style: widget.loading ? const .new(opacity: 0) : null, child: value is IconData ? Icon(value) : value);
  }

  @override
  Widget buildButton() {
    final button = super.buildButton() as Div;
    if (!widget.loading) return button.withRipple();
    final busy = _loadingColors(context, style);
    return button.withRipple(
      color: busy.wave,
      followColor: true,
      foreground: Progress.circle(strokeWidth: 2, color: busy.ring, style: const .new(width: 23, height: 23)),
    );
  }

  /// 加载中仍需识别进度。只调整圆环，不改变禁用文字、图标或普通按钮的热路径。
  ({Color ring, Color wave}) _loadingColors(BuildContext context, Style surface) {
    final custom = widget.style?.resolveEnvironment(context, disabled: true).iconColor;
    final disabled = surface.resolveEnvironment(context, disabled: true);
    final bg = Color.alphaBlend(disabled.bgColor!, Div.of(context).currentBgColor);
    return AndroidContrast.loadingColors(disabled.iconColor!, bg, explicit: custom);
  }
}
