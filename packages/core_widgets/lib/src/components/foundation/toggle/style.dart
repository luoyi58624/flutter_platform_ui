import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 只用于内置标记；自绘控件保留自己的尺寸和反馈。
const defaultToggleStyle = Style(
  minWidth: 32,
  minHeight: 32,
  widthFactor: 1,
  heightFactor: 1,
  alignment: .center,
  borderRadius: .all(.circular(6)),
  userSelect: .none,
  cursor: SystemMouseCursors.click,
  onHover: .new(bgColor: .new(0x102861dd)),
  onTap: .new(bgColor: .new(0x202861dd)),
  onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: 2, outlineColor: .new(0xff2861dd))),
  onDisabled: .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
);
