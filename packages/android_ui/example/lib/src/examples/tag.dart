import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 两组标签共同筛选候选城市，保留偏好和可见列表各自的业务含义。
class TagExample extends StatefulWidget {
  const TagExample({super.key});

  @override
  State<TagExample> createState() => _TagExampleState();
}

class _TagExampleState extends State<TagExample> {
  static const _destinations = {
    '杭州': {'湖泊', '山林', '古镇'},
    '苏州': {'湖泊', '园林', '古镇'},
    '宁波': {'海岛', '山林', '古镇'},
    '无锡': {'湖泊', '园林'},
  };
  static const _initial = ['湖泊'];
  static final _cities = _destinations.keys.toList(growable: false);
  final _filters = ValueNotifier<List<String>>(_initial);
  final _visible = ValueNotifier<List<String>>(_cities);
  late final _plan = Listenable.merge([_filters, _visible]);

  void _reset() {
    _filters.value = _initial;
    _visible.value = _cities;
  }

  @override
  void dispose() {
    _filters.dispose();
    _visible.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '江南周末游',
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Tag(
              style: .new(
                vars: {Tokens.tag: AndroidTagThemeData(type: .primary, variant: .flat)},
              ),
              label: '两天一晚',
            ),
            Tag(
              style: .new(vars: {Tokens.tag: AndroidTagThemeData(type: .success)}),
              label: '高铁直达',
            ),
            Tag(
              style: .new(
                vars: {Tokens.tag: AndroidTagThemeData(type: .warning, variant: .outline)},
              ),
              label: '住宿待订',
            ),
          ],
        ),
        const Divider(),
        const Text('旅行偏好（最多两项）'),
        TagGroup<String>(
          key: const Key('travel-filters'),
          modelValue: _filters,
          max: 2,
          child: Wrap(
            spacing: 8,
            children: [
              for (final label in ['湖泊', '山林', '古镇', '海岛', '园林'])
                Tag(
                  key: ValueKey(label),
                  label: label,
                  style: .new(vars: {Tokens.tag: AndroidTagThemeData(type: .primary)}),
                ),
            ],
          ),
        ),
        const Text('备选城市（至少一座）'),
        TagGroup<String>.closable(
          key: const Key('travel-cities'),
          modelValue: _visible,
          min: 1,
          children: [
            for (final city in _cities)
              Tag(
                label: city,
                style: .new(vars: {Tokens.tag: AndroidTagThemeData(closeSemanticLabel: '移除$city')}),
              ),
          ],
        ),
        const Divider(),
        Wrap(
          alignment: .spaceBetween,
          crossAxisAlignment: .center,
          spacing: 12,
          children: [
            ListenableBuilder(
              listenable: _plan,
              builder: (context, _) {
                final matches = _visible.value
                    .where((city) => _destinations[city]!.containsAll(_filters.value))
                    .toList();
                return Div(
                  semantics: .new(properties: .new(liveRegion: true)),
                  child: Text(
                    matches.isEmpty
                        ? '暂无匹配，请调整偏好'
                        : matches.length == _cities.length
                        ? '全部城市均符合'
                        : '推荐：${matches.join('、')}',
                  ),
                );
              },
            ),
            Tag(
              key: const Key('travel-reset'),
              style: .new(
                vars: {Tokens.tag: AndroidTagThemeData(type: .primary, variant: .text)},
              ),

              onPressed: _reset,
              label: const Row(
                mainAxisSize: .min,
                spacing: 6,
                children: [
                  Icon(Icons.refresh),
                  Div(child: '重置'),
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
