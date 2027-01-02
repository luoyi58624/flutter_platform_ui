import 'package:win_example/src/ui.dart';

/// 长状态和文件名只占一行，完整内容仍能由读屏访问。
class const DemoLine(final String text, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text(text, style: const .new(maxLines: 1, textOverflow: .ellipsis));
}

/// 与示例客户区相同的分组表面，标题不会在现代、深色或高对比度下留下色块。
class const DemoGroup(final String title, final List<Widget> children, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final high = MediaQuery.highContrastOf(context);
    return GroupBox(
      title: title,
      style: .new(
        vars: {
          Tokens.groupBox: GroupBoxThemeData(
            titleStyle: .new(
              bgColor: .new(
                ThemeModeProvider.isDark(context)
                    ? (high ? 0xff000000 : 0xff252525)
                    : (WinFluent.of(context) || high ? 0xffffffff : 0xfff0f0f0),
              ),
            ),
          ),
        },
      ),
      child: Column(mainAxisSize: .min, crossAxisAlignment: .start, spacing: 10, children: children),
    );
  }
}

/// 两个独立区域在窄窗口或大字号下自然改为纵排。
class const DemoPair(final Widget first, final Widget second, {super.key, final double minColumn = 225})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
      if (box.maxWidth < minColumn * 2 * scale + 14) {
        return Column(crossAxisAlignment: .stretch, spacing: 12, children: [first, second]);
      }
      return Row(
        crossAxisAlignment: .start,
        spacing: 14,
        children: [
          Expanded(child: first),
          Expanded(child: second),
        ],
      );
    },
  );
}

/// 文本框、组合框等单行控件的左侧标签；窄布局给编辑器保留一整行。
class const DemoField(final String label, final Widget child, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = MediaQuery.textScalerOf(context).scale(88);
      if (box.maxWidth - width < 172) {
        return Column(crossAxisAlignment: .stretch, spacing: 4, children: [Text(label), child]);
      }
      return Row(
        children: [
          SizedBox(width: width, child: Text(label)),
          Expanded(child: child),
        ],
      );
    },
  );
}

/// 适合对话框的按钮行。按实际内容换行，避免为中英文和系统字号预留硬编码宽度。
class const DemoCommands(final List<Widget> children, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: .center, children: children);
}
