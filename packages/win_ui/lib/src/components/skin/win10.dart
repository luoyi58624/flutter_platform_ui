part of 'index.dart';

const _win10Edges = (
  outline: Color(0xffadadad),
  control: null,
  tab: BorderRadius.zero,
  bubble: BorderRadius.all(.circular(2)),
  row: WinComponents.nativeLines,
  tree: StyleOptions(snapDecoration: true, isAntiAlias: false),
);

extension on ControlSkin {
  /// 不可编辑的组合框与对话框按钮同属 Win32 按钮表面。两者的焦点和禁用文字另行处理。
  Style get _pushSurface => .new(
    options: ControlSkin.nativeEdges,
    bgColor: .new(dark ? 0xff333333 : 0xffe1e1e1),
    border: .all(borderColor: edge),
    color: controlInk,
    iconColor: controlInk,
    onHover: .new(
      bgColor: hotFill,
      border: .all(borderColor: hotEdge),
    ),
    onTap: pushed,
    onDisabled: .new(
      bgColor: .new(dark ? 0xff2b2b2b : 0xffcccccc),
      border: .all(borderColor: .new(dark ? 0xff555555 : 0xffbfbfbf)),
      color: disabledInk,
      iconColor: disabledInk,
    ),
  );
  Style get _pushed => .new(
    bgColor: downFill,
    border: .all(borderColor: downEdge),
  );
  Style get _win10Focus => .new(
    outline: .new(outlineColor: stroke, outlineStyle: .solid, outlineWidth: contrast ? 2 : 1, outlineOffset: 1),
  );
}
