import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';

/// 标签可作为静态内容、独立开关、分组筛选条件或可移除的条目。
class TagPage extends StatefulWidget {
  const TagPage({super.key});

  @override
  State<TagPage> createState() => _TagPageState();
}

class _TagPageState extends State<TagPage> {
  static const _cities = ['杭州', '青岛', '大理'];
  final _visible = ValueNotifier<List<String>>(_cities);
  static const _style = Style(
    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    borderRadius: BorderRadius.all(Radius.circular(8)),
    color: Color(0xff2557b9),
    bgColor: Color(0xffedf3ff),
    iconSize: 14,
    onSelected: Style(bgColor: Color(0xff2861dd), color: Color(0xffffffff)),
    onDisabled: Style(opacity: .45),
    onFocusVisible: Style(outline: Outline(outlineWidth: 2, outlineColor: Color(0xff2861dd))),
  );

  @override
  void dispose() {
    _visible.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '标签',
    child: Scroll(
      children: [
        Padding(
          padding: const .all(24),
          child: Column(
            crossAxisAlignment: .start,
            spacing: 16,
            children: [
              const Text('普通标签与独立切换', style: .new(fontWeight: .w600)),
              const Wrap(
                spacing: 8,
                children: [
                  Tag(label: '旅行计划', style: _style),
                  Tag.toggle(label: '收藏', style: _style),
                ],
              ),
              const Text('旅行偏好 · 最多选两项', style: .new(fontWeight: .w600)),
              TagGroup<String>(
                value: const ['徒步'],
                max: 2,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final label in ['徒步', '美食', '摄影', '骑行']) Tag(label: label, style: _style),
                  ],
                ),
              ),
              const Text('目的地 · 至少保留一项', style: .new(fontWeight: .w600)),
              TagGroup<String>.closable(
                min: 1,
                runSpacing: 8,
                modelValue: _visible,
                children: [for (final city in _cities) Tag(label: city, style: _style)],
              ),
              Tag(label: '恢复全部', style: _style, onPressed: () => _visible.value = _cities),
            ],
          ),
        ),
      ],
    ),
  );
}
