import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../app/index.dart' show Components;

part 'default.dart';

/// 数字、文字或圆点徽章，可单独使用或附着于子节点。
class const Badge({
  super.key,

  /// 被标记的内容
  final Widget? child,

  /// 徽章内容，数字超过 [max] 显示 `max+`；也可直接传文本
  final Object? value,

  /// 数字超过此值时显示上限加号。
  final int max = 99,

  /// 小圆点形态，忽略 [value]
  final bool isDot = false,

  /// 隐藏徽章但保留 [child]
  final bool hidden = false,

  /// 值为 0 时是否仍然显示
  final bool? showZero,

  /// 自定义徽章底色，未设置时使用平台预设。
  final Color? bgColor,

  /// 相对默认位置的偏移（x 正为右、y 正为下）
  final Offset? offset,
}) extends StatefulWidget {
  this : assert(max >= 0);

  @override
  // ignore: no_logic_in_create_state
  BadgeState createState() => Components.instance.createBadgeState();
}

/// 计数截断、显隐和宿主布局由各端共用，不在平台层再嵌套一个徽章。
class BadgeState extends State<Badge> {
  /// 未指定是否显示零值时使用当前平台习惯。
  @protected
  bool get showZero => true;

  /// 当前平台的默认徽章底色，实例颜色优先。
  @protected
  Color get bgColor => _defaultColor;

  String? get _displayValue {
    if (widget.isDot) return null;
    final raw = widget.value;
    if (raw is num) {
      if (raw == 0 && !(widget.showZero ?? showZero)) return null;
      if (raw > widget.max) return '${widget.max}+';
    }
    return raw?.toString();
  }

  Widget _buildMark(String? content) => Div(
    style: (widget.isDot ? _dot : _count).copyWith(bgColor: widget.bgColor ?? bgColor),
    child: content,
  );

  @override
  Widget build(BuildContext context) {
    final content = widget.hidden ? null : _displayValue;
    final visible = !widget.hidden && (widget.isDot || content != null);
    final host = widget.child;
    if (host == null) return visible ? _buildMark(content) : const SizedBox.shrink();
    final extent = widget.isDot ? _dotSize : _height;
    // 宿主始终占同一槽位，切换徽章显隐时不重建其 State。
    return Stack(
      fit: .passthrough,
      clipBehavior: .none,
      children: [
        host,
        if (visible)
          Positioned(
            top: widget.offset?.dy ?? 0,
            right: 1 + extent / 2 - (widget.offset?.dx ?? 0),
            // 按徽章自身尺寸平移，位数变化时仍从同一位置向右延伸。
            child: FractionalTranslation(translation: const .new(1, -.5), child: _buildMark(content)),
          ),
      ],
    );
  }
}
