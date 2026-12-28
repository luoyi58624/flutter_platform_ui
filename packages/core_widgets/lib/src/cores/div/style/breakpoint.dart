import '../../../../flutter_widgets.dart';

/// 按宽度提供响应式断点，只在所读档位的判断结果变化时通知消费者。
///
/// 默认构造沿用最近作用域的宽度基准，根作用域使用窗口宽度；[BreakpointProvider.container] 以自身布局约束的
/// 最大宽度为基准，供容器查询使用。只有作用域读取宽度，后代按所读档位订阅布尔结果，不订阅连续宽度。
/// `Div` 按样式中声明的 xs 到 xl 变体订阅对应档位，未声明响应式变体的视图不依赖此作用域。
class BreakpointProvider extends StatelessWidget {
  /// 创建沿用祖先宽度基准的断点作用域，根作用域使用窗口宽度。
  const BreakpointProvider({super.key, this.data, required this.child}) : container = false;

  /// 创建以自身布局约束最大宽度为基准的断点作用域。
  ///
  /// 需要有限的布局宽度；内部使用 [LayoutBuilder]，不能放在需要固有尺寸或 dry layout 的父级中。
  const BreakpointProvider.container({super.key, this.data, required this.child}) : container = true;

  /// 当前作用域的五档断点配置，null 时沿用最近作用域，根作用域使用默认上界。
  final BreakpointData? data;

  /// 是否以自身布局约束的最大宽度为基准。
  final bool container;

  /// 使用此响应式环境的子树。
  final Widget child;

  /// 极小档位的命中位。
  static const int xsBit = 1;

  /// 移动档位的命中位。
  static const int smBit = 1 << 1;

  /// 平板档位的命中位。
  static const int mdBit = 1 << 2;

  /// 桌面档位的命中位。
  static const int lgBit = 1 << 3;

  /// 大屏档位的命中位。
  static const int xlBit = 1 << 4;

  /// 全部五个档位的掩码。
  static const int allBits = xsBit | smBit | mdBit | lgBit | xlBit;

  /// 读取并订阅最近作用域的整组配置，没有作用域时返回默认上界。
  static BreakpointData of(BuildContext context) =>
      InheritedModel.inheritFrom<_BreakpointScope>(context, aspect: _dataAspect)?.data ?? const BreakpointData();

  /// 只订阅 [mask] 中的档位，返回这些档位当前的命中位。
  ///
  /// 一次调用登记整组档位，只有其中某档的判断结果变化才通知。没有作用域时按窗口宽度和默认上界判断，
  /// 此时订阅窗口尺寸。
  static int matchOf(BuildContext context, int mask) {
    assert((mask & ~allBits) == 0, 'mask 只能包含 xsBit 到 xlBit。');
    if (mask == 0) return 0;
    final element = context.getElementForInheritedWidgetOfExactType<_BreakpointScope>();
    if (element == null) {
      final size = MediaQuery.maybeSizeOf(context);
      if (size == null) {
        throw FlutterError('读取断点变体需要 BreakpointProvider 或 MediaQuery。无 Widget 环境请使用 StyleEngin.resolveWith。');
      }
      return const BreakpointData().match(size.width) & mask;
    }
    context.dependOnInheritedElement(element, aspect: mask);
    return (element.widget as _BreakpointScope).bits & mask;
  }

  @override
  Widget build(BuildContext context) {
    final config = data ?? of(context);
    if (container) {
      return LayoutBuilder(
        builder: (context, constraints) {
          assert(constraints.hasBoundedWidth, 'BreakpointProvider.container 需要有限的布局宽度。');
          return _scope(config, constraints.maxWidth);
        },
      );
    }
    final width =
        context.dependOnInheritedWidgetOfExactType<_BreakpointWidth>()?.width ?? MediaQuery.sizeOf(context).width;
    return _scope(config, width);
  }

  // 宽度单独注入，连续改宽只通知嵌套作用域，档位读者按命中位过滤。
  Widget _scope(BreakpointData config, double width) => _BreakpointWidth(
    width: width,
    child: _BreakpointScope(data: config, bits: config.match(width), child: child),
  );
}

/// 五档响应式宽度上界，未指定的档位使用默认值。
@immutable
class BreakpointData {
  /// 创建独立断点配置。
  const BreakpointData({this.xs = 320, this.sm = 640, this.md = 1024, this.lg = 1920, this.xl = 2560});

  /// 极小设备的宽度上界。
  final double xs;

  /// 移动设备的宽度上界。
  final double sm;

  /// 平板设备的宽度上界。
  final double md;

  /// 桌面设备的宽度上界。
  final double lg;

  /// 大屏设备的宽度上界。
  final double xl;

  /// 计算 [width] 不超过各档上界的命中位，位布局见 [BreakpointProvider.xsBit] 等常量。
  int match(double width) =>
      (width <= xs ? BreakpointProvider.xsBit : 0) |
      (width <= sm ? BreakpointProvider.smBit : 0) |
      (width <= md ? BreakpointProvider.mdBit : 0) |
      (width <= lg ? BreakpointProvider.lgBit : 0) |
      (width <= xl ? BreakpointProvider.xlBit : 0);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BreakpointData && xs == other.xs && sm == other.sm && md == other.md && lg == other.lg && xl == other.xl;

  @override
  int get hashCode => Object.hash(xs, sm, md, lg, xl);
}

// 档位读者以命中位掩码为 aspect，整组配置读者使用独立的高位。
const int _dataAspect = 1 << 5;

class _BreakpointScope extends InheritedModel<int> {
  const _BreakpointScope({required this.data, required this.bits, required super.child});

  final BreakpointData data;
  final int bits;

  @override
  bool updateShouldNotify(_BreakpointScope oldWidget) => data != oldWidget.data || bits != oldWidget.bits;

  @override
  bool updateShouldNotifyDependent(_BreakpointScope oldWidget, Set<int> dependencies) {
    var mask = 0;
    for (final aspect in dependencies) {
      mask |= aspect;
    }
    return (mask & (bits ^ oldWidget.bits)) != 0 || ((mask & _dataAspect) != 0 && data != oldWidget.data);
  }
}

class _BreakpointWidth extends InheritedWidget {
  const _BreakpointWidth({required this.width, required super.child});

  final double width;

  @override
  bool updateShouldNotify(_BreakpointWidth oldWidget) => width != oldWidget.width;
}

/// 独立断点注入的读取入口。
extension BreakpointContextExt on BuildContext {
  /// 最近作用域的整组断点配置，读取时订阅后续变化。
  BreakpointData get breakpoint => BreakpointProvider.of(this);

  /// 是否不超过极小断点，仅在该布尔结果变化时接收断点通知。
  bool get xs => BreakpointProvider.matchOf(this, BreakpointProvider.xsBit) != 0;

  /// 是否不超过移动断点，仅在该布尔结果变化时接收断点通知。
  bool get sm => BreakpointProvider.matchOf(this, BreakpointProvider.smBit) != 0;

  /// 是否不超过平板断点，仅在该布尔结果变化时接收断点通知。
  bool get md => BreakpointProvider.matchOf(this, BreakpointProvider.mdBit) != 0;

  /// 是否不超过桌面断点，仅在该布尔结果变化时接收断点通知。
  bool get lg => BreakpointProvider.matchOf(this, BreakpointProvider.lgBit) != 0;

  /// 是否不超过大屏断点，仅在该布尔结果变化时接收断点通知。
  bool get xl => BreakpointProvider.matchOf(this, BreakpointProvider.xlBit) != 0;

  /// 是否处于移动端布局，与 [sm] 共用同一个订阅。
  bool get isMobile => sm;
  bool get isDesktop => !isMobile;
}
