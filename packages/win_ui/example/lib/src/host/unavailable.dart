import 'machine.dart';

/// Web 构建不导入 dart:io，也不向宿主发送请求。
abstract final class HostPlatform {
  static MachineSource? get current => null;
}
