import 'package:material_ui/material_ui.dart' as material;

import '../widgets/demo_imports.dart';

/// 从顶栏切换两套按钮。保留同一份点击计数，勾选、标题和正在显示的控件始终一致。
class MoreButtonExample extends StatefulWidget {
  const MoreButtonExample({super.key});

  @override
  State<MoreButtonExample> createState() => _MoreButtonExampleState();
}

class _MoreButtonExampleState extends State<MoreButtonExample> {
  static const _names = ['M2 UI', 'Material UI'];
  String _current = _names.first;
  int _count = 0;

  void _increment() => setState(() => _count++);

  /// 不嵌套可点击的复选框。点文字、点框和键盘确认都只执行一次 onPressed。
  Widget get _more => M2MoreButton(
    tooltip: '切换组件库',
    menus: [
      for (final name in _names)
        M2MenuItem(title: name, selected: _current == name, onPressed: () => setState(() => _current = name)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final text = Div.of(context).textStyle;
    // 只为这块预览恢复 M2 默认色，不改变外层画廊的主题和中文字体。
    return Div(
      style: M2Theme.style.merge(
        .new(
          // 原版正文沿用 Windows 系统字体，菜单使用 Roboto Medium。
          fontFamily: 'Segoe UI',
          fontFamilyFallback: [?text.fontFamily, ...?text.fontFamilyFallback],
        ),
      ),
      child: LayoutBuilder(builder: _preview),
    );
  }

  Widget _preview(BuildContext context, BoxConstraints box) {
    final theme = Div.of(context);
    final m2 = _current == _names.first;
    // 窄屏与大字时保留两列可操作的对照，避免禁用按钮单独换行。
    final showDisabled = box.maxWidth >= 360 && MediaQuery.textScalerOf(context).scale(14) <= 16;
    final card = M2Card(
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
            for (final (variant, label, button, withIcon) in [
              (ComponentVariant.base, 'Elevated', material.ElevatedButton.new, material.ElevatedButton.icon),
              (ComponentVariant.flat, 'Filled', material.FilledButton.new, material.FilledButton.icon),
              (ComponentVariant.outline, 'Outlined', material.OutlinedButton.new, material.OutlinedButton.icon),
            ])
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: m2
                    ? [
                        M2Button(type: .primary, variant: variant, onTap: (_) => _increment(), child: label),
                        M2Button(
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
                        if (showDisabled) M2Button(type: .primary, variant: variant, disabled: true, child: 'Disabled'),
                      ]
                    : [
                        button(onPressed: _increment, child: Text(label)),
                        withIcon(onPressed: _increment, icon: const material.Icon(Icons.add), label: const Text('Add')),
                        if (showDisabled) button(onPressed: null, child: const Text('Disabled')),
                      ],
              ),
          ],
        ),
      ),
    );
    return ColoredBox(
      color: theme.bgColor,
      child: Column(
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        children: [
          M2AppBar(
            automaticallyImplyLeading: false,
            ignoreStatusBar: true,
            // 窄屏大字时让菜单覆盖整个标题，避免露出半行文字。
            themeData: showDisabled || box.maxWidth <= 8
                ? null
                : .new(
                    style: .new(
                      vars: {M2Menu: MenuStyle(style: .new(minWidth: box.maxWidth - 8))},
                    ),
                  ),
            title: _current,
            actions: [SizedBox.square(dimension: 48, child: _more)],
          ),
          Padding(
            padding: const .all(8),
            child: m2
                ? card
                : material.Theme(
                    data: material.ThemeData(
                      useMaterial3: false,
                      brightness: theme.isDark ? .dark : .light,
                      colorSchemeSeed: theme.primary,
                    ),
                    child: material.Material(type: .transparency, child: card),
                  ),
          ),
        ],
      ),
    );
  }
}
