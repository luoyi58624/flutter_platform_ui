import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';

/// 同一个带文字的单选框，独立使用时自由切换，放进分组时互斥。
class RadioPage extends StatelessWidget {
  const RadioPage({super.key});

  @override
  Widget build(BuildContext context) => const ExamplePage(
    title: '单选框',
    child: Scroll(
      children: [
        Padding(
          padding: .all(24),
          child: Column(
            crossAxisAlignment: .start,
            spacing: 12,
            children: [
              Text('独立使用', style: .new(fontWeight: .w600)),
              _Choice('记住我的选择'),
              Divider(),
              Text('分组单选 · 布局密度', style: .new(fontWeight: .w600)),
              RadioGroup<String>(
                value: '标准',
                child: Wrap(spacing: 20, children: [_Choice('紧凑'), _Choice('标准'), _Choice('宽松')]),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// 由示例决定如何绑定分组。圆点和文字共用 Radio 的点击区域。
class const _Choice(final String label) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final group = RadioGroup.maybeOf(context);
    return Radio(
      value: group == null ? null : group.modelValue == label,
      toggleable: group?.widget.required != true,
      onChanged: group == null ? null : (_) => group.modelValue = label,
      style: const Style(
        padding: EdgeInsets.symmetric(vertical: 10),
        cursor: SystemMouseCursors.click,
        onFocusVisible: Style(outline: Outline(outlineWidth: 2, outlineColor: Color(0xff2861dd))),
      ),
      builder: (context) {
        final checked = Div.of(context).isSelected;
        return Row(
          mainAxisSize: .min,
          spacing: 8,
          children: [
            Div(
              style: Style(
                width: 18,
                height: 18,
                borderRadius: .circular(9),
                border: checked
                    ? .all(borderWidth: 5, borderColor: const Color(0xff2861dd))
                    : .all(borderWidth: 1.5, borderColor: const Color(0xff919eb3)),
              ),
            ),
            Text(label),
          ],
        );
      },
    );
  }
}
