import 'package:core_widgets/base_widgets.dart' show SwitchState, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../feedback/activity_indicator/index.dart';
import '../../skin/index.dart';
import '../../skin/thumb/index.dart';

/// iOS 开关只绘制轨道、滑块和加载状态，不单独持有表单值。
class IosSwitchState extends SwitchState {
  static const _inset = 2.0;

  @override
  double Function(Size) get dragExtent => super.dragExtent ?? _travel;

  double _travel(Size size) {
    final thumbs = ControlSkin.of(context).thumbs;
    return thumbs.switchTrack.width - 2 * _inset - thumbs.switchThumb.width;
  }

  @override
  Style buildDefaultStyle() => super.buildDefaultStyle().merge(
    .new(
      minHeight: 44,
      widthFactor: 1,
      heightFactor: 1,
      alignment: .center,
      cursor: widget.disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onDisabled: const .new(opacity: .42),
    ),
  );

  @override
  Widget buildIndicator(BuildContext context) {
    final skin = ControlSkin.of(context);
    final track = skin.thumbs.switchTrack;
    final thumb = skin.thumbs.switchThumb;
    final theme = Div.of(context);
    final on = themeData?.trackStyle?.onSelected?.bgColor ?? Color(theme.isDark ? 0xff30d158 : 0xff34c759);
    final off = Color(theme.isDark ? 0xff39393d : 0xffe9e9ea);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final state = Div.of(context);
    final selected = state.isSelected;
    final direction = Directionality.of(context);
    final pressed = !widget.disabled && !loading && state.hasTap;
    final focus = state.hasFocusVisible;
    return ValueListenableBuilder<double?>(
      valueListenable: dragPosition,
      builder: (_, preview, _) => TweenAnimationBuilder<double>(
        tween: .new(end: preview ?? (selected ? 1.0 : 0.0)),
        duration: reduce || preview != null ? .zero : const .new(milliseconds: 200),
        curve: Curves.easeOutCubic,
        child: ControlThumb(
          skin: skin,
          pressed: pressed || preview != null,
          progress: preview ?? (selected ? 1 : 0),
          size: thumb,
          child: loading ? const IosActivityIndicator(radius: 7, color: .new(0xff636366)) : null,
        ),
        builder: (_, position, child) => Div(
          style: .new(
            width: track.width,
            height: track.height,
            padding: const .all(_inset),
            clipBehavior: .none,
            borderRadius: .circular(track.height / 2),
            bgColor: Color.lerp(off, on, position),
            alignment: AlignmentDirectional(position * 2 - 1, 0).resolve(direction),
            outline: focus ? .new(outlineColor: theme.primary, outlineWidth: 2, outlineOffset: 2) : null,
          ),
          child: child,
        ),
      ),
    );
  }
}
