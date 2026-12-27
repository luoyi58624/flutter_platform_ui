import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 让子组件绕自身中心匀速旋转，不改变布局尺寸。
///
/// 按压缩放和旋转分层设置，避免同时改变同一节点的变换：
/// ```dart
/// Button(
///   style: const Style().withTapScale(),
///   onTap: (_) => refresh(),
///   child: LoadingWidget(child: icon),
/// )
/// ```
class LoadingWidget extends StatelessWidget {
  const LoadingWidget({
    super.key,
    this.enabled = true,
    this.duration = const Duration(seconds: 2),
    required this.child,
  });

  /// 为 false 或系统要求减少动画时停在当前角度，恢复后继续旋转。
  final bool enabled;

  /// 旋转一圈的时长，非正值时不旋转。
  final Duration duration;

  /// 需要旋转的内容。
  final Widget child;

  @override
  Widget build(BuildContext context) => Div(
    style: const Style().withLoading(
      enabled: enabled && MediaQuery.maybeDisableAnimationsOf(context) != true,
      duration: duration,
    ),
    child: child,
  );
}
