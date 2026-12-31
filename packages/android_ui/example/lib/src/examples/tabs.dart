import 'package:core_widgets/style.dart' show LinearGradient;
import 'package:core_widgets/widgets.dart' show PageView;

import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 上面是一个共享控制器驱动的横向电台，下面是正文自然撑高、按需保活的普通页签。
class TabsExample extends StatefulWidget {
  const TabsExample({super.key});

  @override
  State<TabsExample> createState() => _TabsExampleState();
}

class _TabsExampleState extends State<TabsExample> {
  static const _stations = [
    ('精选', '一日之声', Icons.headphones, 0xff6342aa),
    ('城市漫游', '街角的清晨', Icons.location_city, 0xff36518c),
    ('自然之声', '松林里的风', Icons.park, 0xff12675c),
    ('午后咖啡馆', '靠窗的位置', Icons.local_cafe, 0xff8a4628),
    ('海边', '潮起灯塔', Icons.sailing, 0xff16648d),
    ('旅行日记', '开往山间', Icons.train, 0xff805137),
    ('雨天', '屋檐下听雨', Icons.umbrella, 0xff455784),
    ('山野露营', '篝火旁边', Icons.landscape, 0xff82602d),
    ('睡前故事', '月光来信', Icons.nights_stay, 0xff513c8b),
    ('晨间速听', '等一场日出', Icons.wb_sunny, 0xff9a412b),
  ];
  final _pages = PageDriver(initialPage: 2);
  bool _center = true;
  bool _arrows = true;

  final _editor = GlobalKey<InputState>();
  final _preview = ValueNotifier('');

  @override
  void dispose() {
    _pages.dispose();
    _preview.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scroll = ScrollConfiguration.of(context);
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 24,
      children: [
        MyCard(
          title: '声音电台 · 点标题或左右滑动换台',
          child: ScrollConfiguration(
            // 桌面上也可以用鼠标拖动标题和正文。
            behavior: scroll.copyWith(dragDevices: {...scroll.dragDevices, .mouse}),
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: 12,
              children: [
                AndroidTabs<String>(
                  controller: _pages,
                  equalWidth: false,
                  centerActive: _center,
                  showArrows: _arrows,
                  tabs: [for (final station in _stations) .new(value: station.$1, label: station.$1)],
                ),
                SizedBox(
                  height: 100 + MediaQuery.textScalerOf(context).scale(28),
                  child: PageView.builder(controller: _pages, itemCount: _stations.length, itemBuilder: _station),
                ),
                Wrap(
                  alignment: .spaceBetween,
                  spacing: 16,
                  children: [
                    Row(
                      mainAxisSize: .min,
                      spacing: 8,
                      children: [
                        const Text('激活项居中'),
                        AndroidSwitch(value: _center, onChanged: (v) => setState(() => _center = v)),
                      ],
                    ),
                    Row(
                      mainAxisSize: .min,
                      spacing: 8,
                      children: [
                        const Text('滚动箭头'),
                        AndroidSwitch(value: _arrows, onChanged: (v) => setState(() => _arrows = v)),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        _draft(),
      ],
    );
  }

  Widget _station(BuildContext context, int index) {
    final (name, title, icon, tone) = _stations[index];
    final color = Color(tone);
    return Div(
      style: .new(
        padding: .symmetric(horizontal: 16),
        borderRadius: .circular(16),
        gradient: LinearGradient(angle: 115, colors: [Color.alphaBlend(const .new(0x55000000), color), color]),
      ),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .start,
              spacing: 8,
              children: [
                Text(
                  '${(index + 1).toString().padLeft(2, '0')}  /  $name',
                  style: const .new(fontSize: 13, color: .new(0xffeeeeee)),
                ),
                Text(
                  title,
                  style: const .new(fontSize: 22, fontWeight: .w600, color: .new(0xffffffff)),
                ),
              ],
            ),
          ),
          Icon(icon, size: 48, color: const .new(0xccffffff)),
        ],
      ),
    );
  }

  Widget _draft() => MyCard(
    title: '活动公告',
    child: AndroidTabs<int>(
      contentStyle: const .new(padding: .only(top: 16)),
      // 预览也会保活。每次切入才取当前正文，不让隐藏的预览随每个按键重建。
      onChanged: (tab) {
        if (tab == 2) _preview.value = _editor.currentState?.text ?? '';
      },
      tabs: [
        .new(
          value: 1,
          label: '草稿',
          child: AndroidInput.textarea(
            value: '周六 09:00 在湖边集合。',
            key: _editor,
            rows: 4,
            maxLength: 200,
            showWordLimit: true,
            placeholder: '输入活动安排',
          ),
        ),
        .new(
          value: 2,
          label: '预览',
          child: ValueListenableBuilder<String>(
            valueListenable: _preview,
            builder: (_, text, _) => Text(text.trim().isEmpty ? '还没有内容' : text, key: const .new('preview')),
          ),
        ),
        const .new(value: 3, label: '历史', disabled: true),
      ],
    ),
  );
}
