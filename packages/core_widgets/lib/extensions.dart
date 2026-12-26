/// 通用扩展入口。只导出扩展，不转导 Flutter 类型、视图内核或组件。
/// 已导入 `cores.dart` 或 `widgets.dart` 时无需重复导入。
library;

export 'src/extensions/axis.dart' show AxisExt, AxisDirectionExt;
export 'src/extensions/brightness.dart' show BrightnessExt;
export 'src/extensions/color.dart' show ColorExt;
export 'src/extensions/geometry.dart' show OffsetExt, SizeExt;
export 'src/extensions/style.dart' show StyleLoadingExt, StyleTapExt;
export 'src/extensions/target_platform.dart' show TargetPlatformExt;
