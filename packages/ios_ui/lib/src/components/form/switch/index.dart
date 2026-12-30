import 'dart:async';

import 'package:core_widgets/base_widgets.dart' show Switch;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../app/index.dart';
import '../../feedback/activity_indicator/index.dart';
import '../../skin/thumb/index.dart';

/// 双态开关。轻点、横拖、空格键和读屏激活均使用基础 [Switch] 的提交逻辑。
class CupertinoSwitch extends StatefulWidget {
  /// 未传初值且没有表单绑定时默认关闭。
  const CupertinoSwitch({
    super.key,
    this.value,
    this.modelValue,
    this.onChanged,
    this.disabled = false,
    this.activeColor,
    this.focusNode,
    this.semanticLabel,
    this.style,
  }) : assert(value == null || modelValue == null);

  /// 初值。父级传入不同值时同步，不触发 [onChanged]。
  final bool? value;

  /// 双向绑定，与 [value] 二选一。
  final ValueNotifier<bool>? modelValue;

  /// 用户切换时可返回 Future，确认成功后才写入模型。等待期间不重复提交。
  final FutureOr<void> Function(bool value)? onChanged;

  /// 禁止切换和聚焦。
  final bool disabled;

  /// 开启时的轨道颜色，默认使用 iOS 绿色。
  final Color? activeColor;

  /// 调用方管理的焦点。
  final FocusNode? focusNode;

  /// 开关控制的功能名称，开关状态由组件另外报告。
  final String? semanticLabel;

  /// 外层交互区域样式，不改变滑钮的行程。
  final Style? style;

  @override
  State<CupertinoSwitch> createState() => _SwitchState();
}

class _SwitchState extends State<CupertinoSwitch> {
  /// 仅在横向手势获胜后有值，取消时回到已确认的位置。
  final _drag = ValueNotifier<double?>(null);

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final track = modern ? const Size(64, 28) : const Size(51, 31);
    final thumb = modern ? const Size(38, 24) : const Size.square(27);
    const inset = 2.0;
    final theme = Div.of(context);
    final on = widget.activeColor ?? Color(theme.isDark ? 0xff30d158 : 0xff34c759);
    final off = Color(theme.isDark ? 0xff39393d : 0xffe9e9ea);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    return Switch(
      value: widget.value,
      modelValue: widget.modelValue,
      onChanged: widget.onChanged,
      disabled: widget.disabled,
      focusNode: widget.focusNode,
      drag: (extent: (_) => track.width - 2 * inset - thumb.width, preview: (value) => _drag.value = value),
      style: Style(
        minHeight: 44,
        widthFactor: 1,
        heightFactor: 1,
        alignment: .center,
        cursor: widget.disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
        onDisabled: .new(opacity: .42),
      ).merge(widget.style),
      builder: (context, loading) {
        final state = Div.of(context);
        final selected = state.isSelected;
        final direction = Directionality.of(context);
        final pressed = !widget.disabled && !loading && state.hasTap;
        final focus = state.hasFocusVisible;
        return ValueListenableBuilder<double?>(
          valueListenable: _drag,
          builder: (_, preview, _) => TweenAnimationBuilder<double>(
            tween: .new(end: preview ?? (selected ? 1.0 : 0.0)),
            duration: reduce || preview != null ? .zero : const .new(milliseconds: 200),
            curve: Curves.easeOutCubic,
            child: ControlThumb(
              modern: modern,
              pressed: pressed || preview != null,
              progress: preview ?? (selected ? 1 : 0),
              size: thumb,
              child: loading ? const CupertinoActivityIndicator(radius: 7, color: .new(0xff636366)) : null,
            ),
            builder: (_, position, child) => Div(
              semantics: widget.semanticLabel == null ? null : .new(label: widget.semanticLabel),
              style: .new(
                width: track.width,
                height: track.height,
                padding: const .all(inset),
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
      },
    );
  }
}
