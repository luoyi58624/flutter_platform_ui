import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../glass.dart';
import '../index.dart';

part 'ios18.dart';
part 'ios26.dart';

/// 轨道与滑钮必须采用一致的几何，避免拖动行程与视觉位置错开。
typedef ThumbMetrics = ({Size switchTrack, Size switchThumb, Size sliderThumb, double liftX, double liftY});

/// 开关和单、双端点滑块共用的滑钮参数。
extension ThumbSkin on ControlSkin {
  ThumbMetrics get thumbs => liquid ? _ios26 : _ios18;
}

typedef _ThumbMaterial = ({Color? fill, Filter? filter, Gradient? gradient, List<BoxShadow> shadow});

/// 开关与滑块的滑钮。只放大绘制，不改变轨道行程或指针命中区域。
class ControlThumb extends StatefulWidget {
  const ControlThumb({
    super.key,
    required this.skin,
    required this.pressed,
    required this.size,
    required this.progress,
    this.focused = false,
    this.child,
  });

  final ControlSkin skin;
  final bool pressed, focused;
  final Size size;

  /// 轨道内的逻辑进度，光源沿物理移动方向扫过滑钮。
  final double progress;
  final Widget? child;

  @override
  State<ControlThumb> createState() => _ThumbState();
}

class _ThumbState extends State<ControlThumb> with GlassSurface {
  @override
  bool get needsLens => widget.skin.liquid && widget.pressed;

  /// 保留细轨道的色彩和进度分界，不把下方的蓝色抹成一片灰。
  @override
  Filter get glassBackdrop => const .new(blur: 1.5, saturate: 1.3);

  /// 静止及高对比度状态下的实色滑钮。
  static const _ThumbMaterial _solid = (
    fill: .new(0xffffffff),
    filter: null,
    gradient: null,
    shadow: [
      .new(color: .new(0x18000000), blurRadius: 2, offset: .new(0, 1)),
      .new(color: .new(0x28000000), blurRadius: 6, offset: .new(0, 2)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final motion = MediaQuery.maybeDisableAnimationsOf(context) != true;
    final glass = widget.skin.canUseGlass(context);
    final metrics = widget.skin.thumbs;
    final vars = Div.of(context);
    final size = widget.size;
    final travel = Directionality.of(context) == .rtl ? 1 - widget.progress : widget.progress;
    final light = Alignment((travel - .5) * 1.4, -.45);
    return TweenAnimationBuilder<double>(
      tween: .new(begin: 0, end: widget.pressed ? 1.0 : 0.0),
      duration: !motion ? .zero : Duration(milliseconds: widget.pressed ? 135 : 210),
      curve: widget.pressed ? Curves.easeOutBack : Curves.easeOutCubic,
      child: widget.child,
      builder: (_, lift, child) {
        // 抬起时由实色逐渐透出轨道，松开过程可以被下一次按压直接反向接管。
        final material = glass && lift > .01 ? _litMaterial(vars.isDark, light, lift) : _solid;
        return Div(
          style: .new(
            width: size.width,
            height: size.height,
            alignment: .center,
            borderRadius: .circular(999),
            bgColor: material.fill,
            backdropFilter: material.filter,
            gradient: material.gradient,
            boxShadow: material.shadow,
            outline: widget.focused ? .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: 2) : null,
            transform: motion && lift > .01 ? .scale(1 + lift * metrics.liftX, 1 + lift * metrics.liftY) : null,
          ),
          child: child,
        );
      },
    );
  }
}
