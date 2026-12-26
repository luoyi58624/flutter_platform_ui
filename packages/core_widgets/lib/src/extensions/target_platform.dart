import 'package:flutter/foundation.dart' show TargetPlatform;

/// 按目标平台判断组件的默认交互方式。
extension TargetPlatformExt on TargetPlatform {
  /// 是否为桌面平台，与窗口尺寸和当前输入设备无关。
  bool get isDesktop => switch (this) {
    .windows || .macOS || .linux => true,
    .android || .fuchsia || .iOS => false,
  };
}
