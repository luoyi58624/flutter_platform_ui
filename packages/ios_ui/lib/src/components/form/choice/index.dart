import 'package:core_widgets/base_widgets.dart' show CheckboxState, RadioState, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../skin/index.dart';

/// iOS 复选标记，半选、表单和组选项直接由公共状态管理。
class IosCheckboxState<T> extends CheckboxState<T> {
  @override
  Style buildDefaultStyle() => super.buildDefaultStyle().merge(_ChoiceBody.styleOf(context));

  @override
  Widget buildContent(BuildContext context) => _ChoiceBody(
    checked: checkState,
    label: widget.label,
    labelStyle: widget.labelStyle,
    size: widget.size,
    marker: widget.builder?.call(context, checkState) ?? (widget.indeterminate ? widget.indeterminateIcon : null),
  );
}

/// iOS 单选标记，与其他平台使用相同的分组焦点和键盘遍历。
class IosRadioState<T> extends RadioState<T> {
  @override
  Style buildDefaultStyle() => super.buildDefaultStyle().merge(_ChoiceBody.styleOf(context));

  @override
  Widget buildContent(BuildContext context) => _ChoiceBody(
    checked: checked,
    radio: true,
    label: widget.label,
    labelStyle: widget.labelStyle,
    size: widget.size,
    marker: widget.builder?.call(context),
  );
}

/// 外层 Div 承担焦点、键盘与单次点击，动画只更新标记，不复制语义动作。
class _ChoiceBody extends StatelessWidget {
  const _ChoiceBody({required this.checked, this.label, this.labelStyle, this.size, this.marker, this.radio = false});
  final bool? checked;
  final Object? label, marker;
  final Style? labelStyle;
  final double? size;
  final bool radio;

  static Style styleOf(BuildContext context) => .new(
    minWidth: 44,
    minHeight: 44,
    padding: const .symmetric(horizontal: 10, vertical: 6),
    direction: Directionality.of(context),
    cursor: SystemMouseCursors.click,
    userSelect: .none,
    fontSize: 17,
    borderRadius: .circular(12),
    onFocusVisible: .new(outline: .new(outlineColor: Div.of(context).primary, outlineWidth: 2)),
    onTap: const .new(opacity: .65),
    onDisabled: const .new(opacity: .38, cursor: SystemMouseCursors.basic),
  );

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final skin = ControlSkin.of(context);
    final ink = vars.textColor;
    final contrast = MediaQuery.highContrastOf(context);
    final indicator = marker == null
        ? TweenAnimationBuilder<double>(
            duration: MediaQuery.disableAnimationsOf(context) ? .zero : const .new(milliseconds: 150),
            curve: Curves.easeOutCubic,
            tween: Tween(end: checked == false ? 0 : 1),
            builder: (context, t, _) => CustomPaint(
              size: const .square(23),
              painter: _Mark(
                t,
                radio,
                checked == null,
                skin.checkboxRadius,
                vars.primary,
                ink.withValues(alpha: contrast ? .85 : .31),
              ),
            ),
          )
        : Div(child: marker);
    final mark = size == null
        ? indicator
        : SizedBox.square(
            dimension: size,
            child: FittedBox(child: indicator),
          );
    if (label == null) return mark;
    return Row(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        mark,
        Flexible(
          child: Div(style: labelStyle, child: label),
        ),
      ],
    );
  }
}

class _Mark extends CustomPainter {
  const _Mark(this.t, this.radio, this.mixed, this.cornerRadius, this.color, this.edge);
  final double t;
  final bool radio, mixed;
  final double cornerRadius;
  final Color color, edge;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final outline = RRect.fromRectAndRadius((Offset.zero & size).deflate(.9), .circular(radio ? r : cornerRadius));
    final ink = Paint()..isAntiAlias = true;
    if (t < 1) {
      ink
        ..style = .stroke
        ..strokeWidth = 1.7
        ..color = edge.withValues(alpha: edge.a * (1 - t));
      canvas.drawRRect(outline, ink);
    }
    if (t <= 0) return;
    ink
      ..style = .fill
      ..color = color.withValues(alpha: color.a * t);
    canvas.drawRRect(outline.inflate(.75), ink);
    ink.color = .fromRGBO(255, 255, 255, t);
    if (radio) {
      canvas.drawCircle(.new(r, r), r * .44 * t, ink);
    } else {
      ink
        ..style = .stroke
        ..strokeWidth = 2.45
        ..strokeCap = .round
        ..strokeJoin = .round;
      final path = mixed
          ? (Path()
              ..moveTo(6, r)
              ..lineTo(17, r))
          : (Path()
              ..moveTo(5.8, 11.8)
              ..lineTo(10, 16)
              ..lineTo(17.5, 7));
      final measure = path.computeMetrics().first;
      canvas.drawPath(measure.extractPath(0, t * measure.length), ink);
    }
  }

  @override
  bool shouldRepaint(_Mark oldDelegate) =>
      t != oldDelegate.t ||
      mixed != oldDelegate.mixed ||
      radio != oldDelegate.radio ||
      color != oldDelegate.color ||
      edge != oldDelegate.edge ||
      cornerRadius != oldDelegate.cornerRadius;
}
