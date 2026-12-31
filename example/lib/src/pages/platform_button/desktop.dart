import 'package:core_widgets/base_widgets.dart' show ButtonState, Components;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 桌面端为每个按钮创建独立的桌面状态。
class DesktopComponents extends Components {
  const DesktopComponents();

  @override
  DesktopButtonState createButtonState() => .new();
}

/// 桌面按钮使用紧凑布局和鼠标悬停反馈。
class DesktopButtonState extends ButtonState {
  static const _style = Style(
    alignment: .center,
    widthFactor: 1,
    padding: .symmetric(horizontal: 20, vertical: 9),
    borderRadius: .all(.circular(6)),
    color: .new(0xffffffff),
    bgColor: .new(0xff2861dd),
    cursor: SystemMouseCursors.click,
    onHover: .new(bgColor: .new(0xff174fcd)),
    onTap: .new(bgColor: .new(0xff133fa4)),
    onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: 3, outlineColor: .new(0xff2861dd))),
    onDisabled: .new(opacity: .4),
  );

  @override
  Style buildStyle() => widget.style ?? _style;
}
