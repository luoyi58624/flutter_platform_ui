import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 数字、文字或圆点徽章，可单独使用或附着于子节点。
class Badge extends StatelessWidget {
  /// 创建数字、文本或圆点徽章。
  const Badge({
    super.key,
    this.child,
    this.value,
    this.max = 99,
    this.isDot = false,
    this.hidden = false,
    this.showZero = true,
    this.bgColor = const .new(0xff2861dd),
    this.offset,
  });

  /// 被标记的内容
  final Widget? child;

  /// 徽章内容，数字超过 [max] 显示 `max+`；也可直接传文本
  final Object? value;

  /// 数字超过此值时显示上限加号。
  final int max;

  /// 小圆点形态，忽略 [value]
  final bool isDot;

  /// 隐藏徽章但保留 [child]
  final bool hidden;

  /// 值为 0 时是否仍然显示
  final bool showZero;

  /// 徽章背景颜色，默认使用蓝底白字。
  final Color bgColor;

  /// 相对默认位置的偏移（x 正为右、y 正为下）
  final Offset? offset;

  static const _height = 18.0;
  static const _dotSize = 8.0;

  String? get _displayValue {
    if (isDot) return null;
    final raw = value;
    if (raw is num) {
      if (!showZero && raw == 0) return null;
      if (raw > max) return '$max+';
    }
    return raw?.toString();
  }

  Widget _buildMark(String? content) {
    final style = isDot
        ? Style(width: _dotSize, height: _dotSize, bgColor: bgColor, borderRadius: .circular(_dotSize / 2))
        : Style(
            height: _height,
            minWidth: _height,
            padding: .symmetric(horizontal: 6),
            alignment: .center,
            bgColor: bgColor,
            color: const Color(0xffffffff),
            fontSize: 12,
            lineHeight: 1,
            softWrap: false,
            borderRadius: .circular(_height / 2),
          );
    return Div(style: style, child: content);
  }

  @override
  Widget build(BuildContext context) {
    final content = hidden ? null : _displayValue;
    final visible = !hidden && (isDot || content != null);
    final host = child;
    if (host == null) return visible ? _buildMark(content) : const SizedBox.shrink();
    final extent = isDot ? _dotSize : _height;
    // 宿主始终占同一槽位，切换徽章显隐时不重建其 State。
    return Stack(
      fit: .passthrough,
      clipBehavior: .none,
      children: [
        host,
        if (visible)
          Positioned(
            top: offset?.dy ?? 0,
            right: 1 + extent / 2 - (offset?.dx ?? 0),
            // 按徽章自身尺寸平移，位数变化时仍从同一位置向右延伸。
            child: FractionalTranslation(translation: const Offset(1, -.5), child: _buildMark(content)),
          ),
      ],
    );
  }
}
