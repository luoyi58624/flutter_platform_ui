part of 'index.dart';

extension<T extends Object> on AndroidSelect<T> {
  Widget _panel(BuildContext context, Widget child) {
    // 在选色前就带入局部面板底色。选择器按触发器定宽，不继承命令菜单的宽度下限。
    final style = AndroidMenu.styleFor(
      context,
      style: .new(style: panelStyle),
    ).style!.copyWith(width: panelStyle?.width, minWidth: panelStyle?.minWidth, maxWidth: panelStyle?.maxWidth);
    // 不改业务指定的内边距。横屏软键盘上方只够展示一项时，优先留给选项本身。
    if (panelStyle?.padding != null || style.padding != const EdgeInsets.symmetric(vertical: 8)) {
      return Div(style: style, child: child);
    }
    final extent = math.max(optionExtent, MediaQuery.textScalerOf(context).scale(24) + 24);
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = ((constraints.maxHeight - extent) / 2).clamp(0.0, 8.0);
        return Div(
          style: inset == 8 ? style : style.copyWith(padding: EdgeInsets.symmetric(vertical: inset)),
          child: child,
        );
      },
    );
  }

  Style _option(BuildContext context, SelectOptionState<T> option) {
    final item = MenuItem(
      title: option.option.label,
      selected: option.selected,
      disabled: option.disabled,
      style: optionStyle,
    );
    final base = AndroidMenuItem.styleFor(context, item);
    // 选项本身不接收键盘焦点，使用菜单已校正过的同一层焦点色。
    final active = option.active ? base.onFocusVisible?.bgColor : null;
    return base.copyWith(onSelected: null, bgColor: active ?? base.bgColor).merge(optionStyle);
  }
}

class _SelectTransition extends PopupTransition {
  const _SelectTransition();
  @override
  Widget build(BuildContext context, animation, Widget child) {
    final progress = animation.drive(CurveTween(curve: Curves.easeOut));
    return FadeTransition(
      opacity: progress,
      child: ScaleTransition(
        alignment: Popup.watch(context)?.geometry?.origin ?? Alignment.topCenter,
        scale: progress.drive(Tween(begin: .92, end: 1.0)),
        child: child,
      ),
    );
  }
}
