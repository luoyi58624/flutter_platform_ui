import '../widgets/demo_imports.dart';

/// 用同一组 AndroidButton 对比两种配色与圆角，切换时保留计数、焦点和按钮状态。
class MoreButtonExample extends StatefulWidget {
  const MoreButtonExample({super.key});

  @override
  State<MoreButtonExample> createState() => _MoreButtonExampleState();
}

class _MoreButtonExampleState extends State<MoreButtonExample> {
  int _current = 0;
  int _count = 0;

  void _increment() => setState(() => _count++);

  /// 不嵌套可点击的复选框。点文字、点框和键盘确认都只执行一次 onPressed。
  Widget _more(List<String> names) => AndroidMoreButton(
    tooltip: '切换按钮样式',
    menus: [
      for (final (index, name) in names.indexed)
        AndroidMenuItem(title: name, selected: _current == index, onPressed: () => setState(() => _current = index)),
    ],
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: _preview);

  Widget _preview(BuildContext context, BoxConstraints box) {
    final theme = Div.of(context);
    final version = (ComponentProvider.of(context) as AndroidComponents).version;
    final names = [version == .m3 ? 'M3 UI' : 'M2 UI', 'Material UI'];
    // 只在卡片内切换样式，顶栏和更多菜单保留原来的主题和位置。
    final tone = theme.isDark ? const Color(0xff90caf9) : const Color(0xff1565c0);
    final alternate = Style(
      vars: {ThemeType.primary: tone, Tokens.button: const ButtonThemeData(rounded: 4, iconSize: 18)},
    );
    // 窄屏与大字时保留两列可操作的对照，避免禁用按钮单独换行。
    final showDisabled = box.maxWidth >= 360 && MediaQuery.textScalerOf(context).scale(14) <= 16;
    final card = AndroidCard(
      child: Padding(
        padding: const .all(16),
        child: Column(
          crossAxisAlignment: .stretch,
          spacing: 12,
          children: [
            Wrap(
              alignment: .spaceBetween,
              crossAxisAlignment: .center,
              spacing: 8,
              children: [
                const Div(
                  style: .new(fontSize: 16, fontWeight: .w600, lineHeight: 1.2),
                  child: 'Button',
                ),
                Div(style: const .new(fontSize: 14), child: '点击次数：$_count'),
              ],
            ),
            for (final (variant, label) in [
              (ComponentVariant.base, version == .m3 ? 'Filled' : 'Elevated'),
              (ComponentVariant.flat, version == .m3 ? 'Tonal' : 'Filled'),
              (ComponentVariant.outline, 'Outlined'),
            ])
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  AndroidButton(type: .primary, variant: variant, onTap: (_) => _increment(), child: label),
                  AndroidButton(
                    type: .primary,
                    variant: variant,
                    onTap: (_) => _increment(),
                    child: const Row(
                      mainAxisSize: .min,
                      spacing: 6,
                      children: [
                        Icon(Icons.add),
                        Div(child: 'Add'),
                      ],
                    ),
                  ),
                  if (showDisabled) AndroidButton(type: .primary, variant: variant, disabled: true, child: 'Disabled'),
                ],
              ),
          ],
        ),
      ),
    );
    return Div(
      style: .new(bgColor: theme.bgColor),
      child: Column(
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        children: [
          AndroidAppBar(
            automaticallyImplyLeading: false,
            ignoreStatusBar: true,
            title: names[_current],
            actions: [SizedBox.square(dimension: 48, child: _more(names))],
          ),
          Padding(
            padding: const .all(8),
            child: Div(style: _current == 0 ? null : alternate, child: card),
          ),
        ],
      ),
    );
  }
}
