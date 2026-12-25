import 'package:flutter/foundation.dart' show defaultTargetPlatform;

/// 内置组件和选区几何共用的平台分组。Fuchsia 沿用 Android 的外观与交互。
enum PlatformFamily {
  desktop,
  android,
  ios;

  static PlatformFamily get current => switch (defaultTargetPlatform) {
    .windows || .macOS || .linux => desktop,
    .android || .fuchsia => android,
    .iOS => ios,
  };
}
