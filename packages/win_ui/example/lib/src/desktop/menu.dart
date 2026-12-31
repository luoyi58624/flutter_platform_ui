import 'package:win_example/src/ui.dart';

/// 桌面与文件窗口共享的外壳菜单约定，只调整显示，不改选择模型和按键匹配。
abstract final class ShellMenu {
  /// 资源管理器不列出剪切、复制、粘贴等组合键。只隐藏文字列，保留原快捷键与右侧展开留白。
  static MenuStyle? fileStyle(BuildContext context) =>
      (Div.of(context).getVar<bool>(#win7) ?? (Components.instance as WinComponents).win7) ||
          MediaQuery.highContrastOf(context)
      ? null
      : .new(shortcutPolicy: .hidden, trailingGap: 57 - 1.5 / MediaQuery.devicePixelRatioOf(context));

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
  Widget build(BuildContext context) {
    final dot = SizedBox.square(
      dimension: 6,
      child: Div(
        style: .new(borderRadius: const BorderRadius.all(.circular(999)), bgColor: Div.of(context).textStyle.color),
      ),
    );
    // 外壳的单选符号比文件图标靠外三个物理像素；Aero 的选中框仍居中。
    if ((Div.of(context).getVar<bool>(#win7) ?? (Components.instance as WinComponents).win7) ||
        MediaQuery.highContrastOf(context)) {
      return dot;
    }
    final pixel = 1 / MediaQuery.devicePixelRatioOf(context);
    final offset = (Directionality.of(context) == .rtl ? 3 : -3) * pixel;
    return Div(
      style: .new(transform: .translate(offset)),
      child: dot,
    );
  }
}

class _DeleteKey extends Shortcut {
  const _DeleteKey() : super(.delete);

  @override
  String get label => 'Del';
}
