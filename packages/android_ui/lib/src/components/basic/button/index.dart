import 'package:android_ui/src/core.dart';

import '../../../app/index.dart';
import '../../../commons/contrast.dart';
import '../../../commons/ripple.dart';
import '../../../commons/shadow.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 按钮。外观和波纹由本组件提供，交互、焦点与语义由 [Button] 处理。
class const AndroidButton({
  super.key,

  /// 实心按钮按背景明暗取字色，文字和描边按钮直接使用语义色。
  final ThemeType? type,
  final ComponentVariant variant = .base,
  final Style? style,
  final Event? event,

  /// 点击简写，显式 [Event.onTap] 优先。
  final EventHandler<TapEventDetails>? onTap,
  final bool disabled = false,

  /// 保留内容尺寸和读屏名称，显示进度环并阻止重复激活。
  final bool loading = false,
  final bool block = false,

  /// 仅扩大点击和读屏区域，不拉高背景与波纹。例如弹窗操作使用 48。
  final double? minTapHeight,
  final bool autofocus = false,
  final FocusNode? focusNode,
  final String? semanticLabel,
  final Object? child,
}) extends StatelessWidget {
  this : assert(minTapHeight == null || minTapHeight >= 0 && minTapHeight < double.infinity);

  @override
  Widget build(BuildContext context) {
    final preset = ComponentProvider.of(context) as AndroidComponents;
    final surface = (switch (preset.version) {
      .m2 => _m2Surface(context),
      .m3 => _m3Surface(context),
    }).merge(style);
    final busy = loading ? _loadingColors(context, surface) : null;
    final value = child;
    final content = value is IconData ? Icon(value) : value;
    final height = minTapHeight;
    final controller = height == null ? null : AndroidRippleController();
    Widget decorate(Div view) => view.withRipple(
      controller: controller,
      color: busy?.wave,
      followColor: loading,
      foreground: busy == null
          ? null
          : Progress.circle(strokeWidth: 2, color: busy.ring, style: const .new(width: 23, height: 23)),
    );
    final face = Div(style: loading ? const .new(opacity: 0) : null, child: content);
    final button = Button(
      inheritTheme: false,
      event: event,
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
                return decorate(
                  Div(
                    disabled: disabled || loading,
                    style: surface
                        .copyWith(onFocus: null, onFocusVisible: null, onTap: null)
                        .merge(host.hasHover ? surface.onHover : null)
                        .merge(host.hasFocus ? surface.onFocus : null)
                        .merge(host.hasFocusVisible ? surface.onFocusVisible : null)
                        .merge(host.hasTap ? surface.onTap : null),
                    child: face,
                  ),
                );
              },
            ),
    );
    return controller == null ? decorate(button) : Div(event: controller.event, child: button);
  }
}
