import 'package:core_widgets/base_widgets.dart' show PopupBubble;
import 'package:core_widgets/cores.dart' show Div, Popup, PopupPlacement, PopupState, Scroll, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show BoxShadow, Style;
import 'package:flutter/services.dart';

import '../../basic/button/index.dart';
import '../../basic/command/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

/// 触发按钮和面板共用同一组指令。通过 [WinFlyoutState.isOpen] 绘制按钮的选中态，
/// 不需要把焦点、定位或动画状态复制到页面。
typedef WinFlyoutBuilder = Widget Function(BuildContext context, WinFlyoutState flyout);

/// 锚定在按钮、列表行等目标上的非模态面板。内容仅在打开时挂载，
/// 关闭恢复焦点，点击另一个控件不会吞掉该次点击。
///
/// [trigger] 只需调用 [WinFlyoutState.toggle]。面板可以放输入框、确认操作或次级菜单；
/// 需要命令路由和逐级菜单时应改用 WinPopupMenu。
class const WinFlyout({
  super.key,
  required final WinFlyoutBuilder trigger,
  required final WinFlyoutBuilder builder,
  final PopupPlacement placement = .bottom,
  final double width = 308,
  final EdgeInsetsGeometry padding = const .all(14),
  final bool showTail = false,
  final bool lightDismiss = true,
  final ValueChanged<bool>? onOpenChanged,
  final String? semanticLabel,
}) extends StatefulWidget {
  this : assert(width > 0 && width < double.infinity);

  @override
  WinFlyoutState createState() => WinFlyoutState();
}

/// 支持通过键盘或外部命令开关浮层。控件移除时同时释放弹出树和焦点。
class WinFlyoutState extends State<WinFlyout> {
  final _popup = GlobalKey<PopupState>();
  final _scope = FocusScopeNode(traversalEdgeBehavior: .closedLoop);

  bool get isOpen => _popup.currentState?.isOpen ?? false;

  /// 已打开时不重新获取焦点。
  void open() {
    if (!isOpen) _popup.currentState?.open();
  }

  void close() => _popup.currentState?.close();

  void toggle() => isOpen ? close() : open();

  void _changed(bool value) {
    // 面板卸载由独立 FocusScope 退回上一个焦点。外部按下已认领新焦点时不能再次申请，
    // 因为根部 TapRegion 收到的 down 晚于被点击控件，重复申请会抢走刚切过去的焦点。
    setState(() {});
    widget.onOpenChanged?.call(value);
  }

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tail = widget.showTail && widget.placement != .center;
    return Popup(
      key: _popup,
      placement: widget.placement,
      offset: widget.placement.spacingOffset(tail ? 12 : 4),
      dismissOn: {if (widget.lightDismiss) .outsidePress, .escape},
      onOpenChanged: _changed,
      transition: MediaQuery.disableAnimationsOf(context)
          ? null
          : const .slide(duration: .new(milliseconds: 115), reverseDuration: .zero, distance: 6),
      builder: (context) => _panel(context, tail),
      child: Builder(
        builder: (context) => TapRegion(
          // 触发器属于本面板的点击范围。第二次点按只关闭一次，不会在抬起时重新打开。
          groupId: _popup.currentState,
          child: widget.trigger(context, this),
        ),
      ),
    );
  }

  Widget _panel(BuildContext context, bool tail) {
    final skin = ControlSkin.of(context);
    final bubble = tail && !skin.contrast;
    final child = Div(
      semantics: .new(container: true, label: widget.semanticLabel, explicitChildNodes: true),
      style: Style(
        width: widget.width,
        fontSize: skin.fluent ? 14 : 13,
        color: skin.ink,
        iconColor: skin.ink,
        options: ControlSkin.nativeEdges,
        bgColor: bubble ? null : skin.paper,
        border: bubble ? null : .all(borderColor: skin.edge),
        boxShadow: bubble || skin.contrast
            ? null
            : const [BoxShadow(color: .new(0x30000000), blurRadius: 9, offset: .new(0, 3))],
      ),
      child: FocusScope(
        node: _scope,
        autofocus: true,
        onKeyEvent: (_, e) {
          if (e is! KeyDownEvent || e.logicalKey != .escape) return .ignored;
          close();
          return .handled;
        },
        child: Scroll(
          children: [Padding(padding: widget.padding, child: widget.builder(context, this))],
        ),
      ),
    );
    if (!bubble) return child;
    return PopupBubble(
      color: skin.paper,
      radius: skin.edges.bubble,
      size: 9,
      shadows: const [BoxShadow(color: .new(0x40000000), blurRadius: 12, offset: .new(0, 4))],
      child: child,
    );
  }
}

/// 带指向箭头、关闭命令与可选主操作的引导提示。靠近屏幕边缘时箭头跟随实际展开方向。
/// [action] 完成前会先关闭提示，以便打开新的对话框或改变当前页面。
class const WinTeachingTip({
  super.key,
  required final WinFlyoutBuilder trigger,
  required final String title,
  required final String message,
  final Widget? icon,
  final Widget? hero,
  final String? actionLabel,
  final VoidCallback? action,
  final String closeLabel = '关闭提示',
  final PopupPlacement placement = .top,
  final ValueChanged<bool>? onOpenChanged,
  final GlobalKey<WinFlyoutState>? flyoutKey,
}) extends StatelessWidget {
  this : assert((action == null) == (actionLabel == null));

  @override
  Widget build(BuildContext context) => WinFlyout(
    key: flyoutKey,
    trigger: trigger,
    placement: placement,
    width: 320,
    showTail: true,
    padding: .zero,
    semanticLabel: title,
    onOpenChanged: onOpenChanged,
    builder: (context, flyout) => Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        ?hero,
        Padding(
          padding: const .fromLTRB(16, 10, 8, 16),
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .start,
            spacing: 9,
            children: [
              Row(
                spacing: 8,
                children: [
                  ?icon,
                  Expanded(
                    child: Text(title, style: const .new(fontSize: 15, fontWeight: .w600)),
                  ),
                  WinCommandButton(
                    width: 30,
                    height: 30,
                    tooltip: closeLabel,
                    onPressed: flyout.close,
                    child: const WinIcon(.close, size: 12),
                  ),
                ],
              ),
              Padding(
                padding: const .only(right: 8),
                child: Text(message, style: const .new(lineHeight: 1.45)),
              ),
              if (action case final run?)
                WinButton(
                  primary: true,
                  onTap: (_) {
                    flyout.close();
                    run();
                  },
                  child: actionLabel!,
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
