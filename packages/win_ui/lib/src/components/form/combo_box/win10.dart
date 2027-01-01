part of 'index.dart';

extension<T extends Object> on WinSelectState<T> {
  Style _win10Panel(BuildContext context, ControlSkin skin) {
    final edge = skin.dark
        ? 0xff636363
        : skin.fluent
        ? 0xffd1d1d1
        : 0xffbfbfbf;
    return .new(
      options: skin.fluent
          ? WinSelectState._fluentEdges
          : skin.classic
          ? ControlSkin.nativeEdges
          : null,
      bgColor: skin.fluent && !skin.contrast ? Color(skin.dark ? 0xff303030 : 0xfff2f2f2) : skin.paper,
      color: skin.controlInk,
      border: .all(borderColor: skin.classic || skin.contrast ? skin.editEdge : .new(edge)),
      padding: skin.fluent ? WinSelectState._fluentInsets(context) : const .all(1),
      fontSize: skin.controlFontSize,
      lineHeight: 1.3,
    );
  }

  Style _win10Trigger(ControlSkin skin, bool open) {
    // 可编辑框保留白底，非编辑框才使用与普通按钮相同的灰底。展开时保持按压反馈。
    if (widget.searchable) {
      final active = Style(border: .all(borderColor: skin.hotEdge));
      return .new(
        options: ControlSkin.nativeEdges,
        border: open ? active.border : .all(borderColor: skin.editEdge),
        onHover: .new(border: .all(borderColor: skin.editHover)),
        onFocus: active,
      );
    } else {
      return skin.pushSurface.copyWith(
        onFocusVisible: Style(
          outline: .new(outlineColor: skin.controlInk, outlineStyle: .dotted, outlineWidth: 1, outlineOffset: -3),
        ),
        onHover: open ? skin.pushed : skin.pushSurface.onHover,
        bgColor: open ? skin.pushed.bgColor : skin.pushSurface.bgColor,
        border: open ? skin.pushed.border : skin.pushSurface.border,
      );
    }
  }
}
