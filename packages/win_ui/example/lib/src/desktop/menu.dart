import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 桌面与文件窗口共享的外壳菜单约定，只调整显示，不改选择模型和按键匹配。
abstract final class ShellMenu {
  /// Windows 用 Del 表示向前删除；核心跨平台快捷键保留原来的键帽符号。
  static const Shortcut delete = _DeleteKey();

  /// 双击执行的默认命令在文件菜单中用粗体标出。
  static const defaultAction = Style(fontWeight: .w700);

  /// 单选组用圆点；独立开关仍使用 WinContextMenu 的勾号。
  static MenuItem choice({required String title, required bool selected, required VoidCallback onPressed}) =>
      .new(title: title, selected: selected, leading: selected ? const _ChoiceMark() : null, onPressed: onPressed);
}

class _ChoiceMark extends StatelessWidget {
  const _ChoiceMark();

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 6,
    child: DecoratedBox(
      decoration: BoxDecoration(shape: .circle, color: IconTheme.of(context).color),
    ),
  );
}

class _DeleteKey extends Shortcut {
  const _DeleteKey() : super(.delete);

  @override
  String get label => 'Del';
}
