import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

const _channel = MethodChannel('el/android_process_text_icons');

/// 读取已查询到的系统动作图标，由 Android 宿主的可选插件提供。
Future<Map<String, Uint8List>> queryProcessTextIcons(List<String> ids) async {
  try {
    return await _channel.invokeMapMethod<String, Uint8List>('queryIcons', ids) ?? const {};
  } on MissingPluginException {
    return const {};
  } on PlatformException {
    return const {};
  }
}

/// 附带 Android 原生图标的文本处理动作。
class ProcessTextMenuItem extends ContextMenuButtonItem {
  const ProcessTextMenuItem({required super.label, required super.onPressed, required this.icon});

  final Uint8List? icon;
}
