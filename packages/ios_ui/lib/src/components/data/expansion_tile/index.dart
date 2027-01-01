import 'package:core_widgets/base_widgets.dart' show TokenExt, ListTile;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../list_section/index.dart';

/// 控制分组的展开状态，可共享给多个折叠行。由创建者负责释放。
class IosExpansionTileController extends ValueNotifier<bool> {
  /// 默认折叠。
  IosExpansionTileController({bool initiallyExpanded = false}) : super(initiallyExpanded);

  /// 展开并显示内容。
  void expand() => value = true;

  /// 折叠并移除内容的焦点和可访问性节点。
  void collapse() => value = false;

  /// 反转展开状态。
  void toggle() => value = !value;
}

/// 带旋转箭头的可折叠列表行。标题使用设置行原有的键盘、语义和禁用逻辑。
class IosExpansionTile extends StatefulWidget {
  /// [controller] 优先于 [initiallyExpanded]。默认折叠后释放子树。
  const IosExpansionTile({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.leading,
    this.additionalInfo,
    this.controller,
    this.initiallyExpanded = false,
    this.maintainState = false,
    this.disabled = false,
    this.onExpansionChanged,
  });

  /// 主标题、副标题、前缀和箭头前的补充内容。
  final Object title;
  final Object? subtitle, leading, additionalInfo;

  /// 从上到下排列，不再创建嵌套滚动区域。
  final List<Widget> children;

  /// 外部控制器。切换控制器时直接采用新值，不触发业务回调。
  final IosExpansionTileController? controller;

  /// 默认展开状态；折叠后是否保留输入值等子树状态。
  final bool initiallyExpanded, maintainState;

  /// 禁止用户切换，仍允许控制器操作。
  final bool disabled;

  /// 标题或控制器引起的展开状态变化，不等候过渡完成。
  final ValueChanged<bool>? onExpansionChanged;

  @override
  State<IosExpansionTile> createState() => _ExpansionState();
}

class _ExpansionState extends State<IosExpansionTile> with SingleTickerProviderStateMixin {
  late bool _open;
  late final AnimationController _progress;
  late final CurvedAnimation _motion;

  @override
  void initState() {
    super.initState();
    _open = widget.controller?.value ?? widget.initiallyExpanded;
    _progress = .new(vsync: this, value: _open ? 1 : 0, duration: const .new(milliseconds: 250));
    _motion = .new(parent: _progress, curve: Curves.easeInOutCubic);
    widget.controller?.addListener(_read);
  }

  @override
  void didUpdateWidget(IosExpansionTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    oldWidget.controller?.removeListener(_read);
    widget.controller?.addListener(_read);
    _open = widget.controller?.value ?? _open;
    _progress.value = _open ? 1 : 0;
  }

  void _read() => _setOpen(widget.controller!.value);

  void _setOpen(bool next) {
    if (next == _open) return;
    setState(() => _open = next);
    if (MediaQuery.disableAnimationsOf(context)) {
      _progress.value = _open ? 1 : 0;
    } else if (_open) {
      _progress.forward();
    } else {
      _progress.reverse();
    }
    widget.onExpansionChanged?.call(next);
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_read);
    _motion.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final turns = Directionality.of(context) == .rtl ? -.25 : .25;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        Div(
          semantics: .new(expanded: _open),
          child: ListTile(
            title: widget.additionalInfo == null
                ? widget.title
                : Row(
                    mainAxisAlignment: .spaceBetween,
                    spacing: 6,
                    children: [
                      Expanded(child: Div(child: widget.title)),
                      Flexible(
                        child: Div(
                          style: .new(
                            maxLines: 1,
                            textOverflow: .ellipsis,
                            fontSize: 16,
                            color: Div.of(context).textColor
                                .withValues(alpha: MediaQuery.highContrastOf(context) ? .85 : .58),
                          ),
                          child: widget.additionalInfo,
                        ),
                      ),
                    ],
                  ),
            subtitle: widget.subtitle,
            leading: widget.leading,

            disabled: widget.disabled,
            trailing: RotationTransition(
              turns: _motion.drive(Tween<double>(begin: 0, end: turns)),
              child: IosListTileChevron(color: Div.of(context).primary),
            ),
            onTap: (_) {
              final controller = widget.controller;
              if (controller == null) {
                _setOpen(!_open);
              } else {
                controller.toggle();
              }
            },
          ),
        ),
        // 仅在折叠动画结束后卸载。收起时立即停止命中、聚焦和读屏。
        AnimatedBuilder(
          animation: _progress,
          child: ExcludeFocus(
            excluding: !_open,
            child: ExcludeSemantics(
              excluding: !_open,
              child: IgnorePointer(
                ignoring: !_open,
                child: Column(mainAxisSize: .min, crossAxisAlignment: .stretch, children: widget.children),
              ),
            ),
          ),
          builder: (context, child) {
            final hidden = !_open && _progress.isDismissed;
            if (hidden && !widget.maintainState) return const SizedBox.shrink();
            return Offstage(
              offstage: hidden,
              child: TickerMode(
                enabled: !hidden,
                child: SizeTransition(sizeFactor: _motion, alignment: .topCenter, child: child),
              ),
            );
          },
        ),
      ],
    );
  }
}
