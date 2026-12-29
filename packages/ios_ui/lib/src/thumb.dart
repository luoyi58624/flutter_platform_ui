import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'glass.dart';

/// 开关与滑块的滑钮。只放大绘制，不改变轨道行程或指针命中区域。
class ControlThumb extends StatefulWidget {
  const ControlThumb({
    super.key,
    required this.modern,
    required this.pressed,
    required this.size,
    this.focused = false,
    this.child,
  });

  final bool modern, pressed, focused;
  final Size size;
  final Widget? child;

  @override
  State<ControlThumb> createState() => _ThumbState();
}

class _ThumbState extends State<ControlThumb> with GlassSurface {
  @override
  bool get needsLens => widget.modern && widget.pressed;

  /// 保留细轨道的色彩和进度分界，不把下方的蓝色抹成一片灰。
  @override
  Filter get glassBackdrop => const .new(blur: 1.5, saturate: 1.3);

  static const _shadow = <BoxShadow>[
    .new(color: .new(0x18000000), blurRadius: 2, offset: .new(0, 1)),
    .new(color: .new(0x28000000), blurRadius: 6, offset: .new(0, 2)),
  ];

  @override
  Widget build(BuildContext context) {
    final motion = MediaQuery.maybeDisableAnimationsOf(context) != true;
    final glass = needsLens && !MediaQuery.highContrastOf(context);
    final size = widget.size;
    return Div(
      style: .new(
        width: size.width,
        height: size.height,
        alignment: .center,
        borderRadius: .circular(999),
        bgColor: glass ? const .new(0x32ffffff) : const .new(0xffffffff),
        backdropFilter: glass ? glassFilter : null,
        boxShadow: glass ? GlassSurface.reflections : _shadow,
        outline: widget.focused ? .new(outlineColor: Div.of(context).primary, outlineWidth: 2, outlineOffset: 2) : null,
        transform: motion && widget.pressed ? .scale(widget.modern ? 1.16 : 1.06) : null,
        transition: motion ? const [.field(.transform, .new(milliseconds: 160), Curves.easeOutBack)] : null,
      ),
      child: widget.child,
    );
  }
}
