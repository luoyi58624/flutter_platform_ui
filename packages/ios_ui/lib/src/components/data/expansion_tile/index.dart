import 'package:core_widgets/base_widgets.dart' show TokenExt, ListTile;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../list_section/index.dart';

/// 带旋转箭头的可折叠列表行。标题使用设置行原有的键盘、语义和禁用逻辑。
///
/// [controller] 优先于 [initiallyExpanded]。默认折叠后释放子树。
class const IosExpansionTile({
  super.key,

  /// 主标题可直接放包含徽章等补充信息的行。
  required final Object title,

  /// 从上到下排列，不再创建嵌套滚动区域。
  required final List<Widget> children,
  final Object? subtitle,
  final Object? leading,

  /// 外部控制器。切换控制器时直接采用新值，不触发业务回调。
  final ExpansibleController? controller,

  /// 默认展开状态；折叠后是否保留输入值等子树状态。
  final bool initiallyExpanded = false,
  final bool maintainState = false,

  /// 禁止用户切换，仍允许控制器操作。
  final bool disabled = false,

  /// 标题或控制器引起的展开状态变化，不等候过渡完成。
  final ValueChanged<bool>? onExpansionChanged,
}) extends StatefulWidget {
  @override
  State<IosExpansionTile> createState() => _ExpansionState();
}

class _ExpansionState extends State<IosExpansionTile> {
  late ExpansibleController _controller;

  @override
  void initState() {
    super.initState();
    _attach(widget.initiallyExpanded);
  }

  /// 外部控制器优先；切回内置控制器时沿用当前展开值，不重放回调。
  void _attach(bool open) {
    _controller = widget.controller ?? .new();
    if (widget.controller == null && open) _controller.expand();
    _controller.addListener(_changed);
  }

  void _changed() => widget.onExpansionChanged?.call(_controller.isExpanded);

  @override
  void didUpdateWidget(IosExpansionTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    final open = _controller.isExpanded;
    _controller.removeListener(_changed);
    if (oldWidget.controller == null) _controller.dispose();
    _attach(open);
  }

  @override
  void dispose() {
    _controller.removeListener(_changed);
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Expansible(
    controller: _controller,
    maintainState: widget.maintainState,
    animationStyle: .new(
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const .new(milliseconds: 250),
      curve: Curves.easeInOutCubic,
    ),
    headerBuilder: (context, animation) => Div(
      semantics: .new(expanded: _controller.isExpanded),
      child: ListTile(
        title: widget.title,
        subtitle: widget.subtitle,
        leading: widget.leading,
        disabled: widget.disabled,
        trailing: RotationTransition(
          turns: animation
              .drive(CurveTween(curve: Curves.easeInOutCubic))
              .drive(Tween<double>(begin: 0, end: Directionality.of(context) == .rtl ? -.25 : .25)),
          child: IosListTileChevron(color: Div.of(context).primary),
        ),
        onTap: (_) => _controller.toggle(),
      ),
    ),
    // 收起立即禁止交互，动画结束后再由 Expansible 暂停或卸载正文。
    bodyBuilder: (context, _) => ExcludeFocus(
      excluding: !_controller.isExpanded,
      child: ExcludeSemantics(
        excluding: !_controller.isExpanded,
        child: IgnorePointer(
          ignoring: !_controller.isExpanded,
          child: Column(mainAxisSize: .min, crossAxisAlignment: .stretch, children: widget.children),
        ),
      ),
    ),
  );
}
