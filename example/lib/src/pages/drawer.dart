import 'package:core_widgets/base_widgets.dart' show Button, Divider, Drawer, DrawerScrollMode, ListGroup, ListTile;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';

/// 四个停靠方向共用一份城市列表，底部抽屉可对照三种嵌套滚动方式。
class DrawerPage extends StatefulWidget {
  const DrawerPage({super.key});

  @override
  State<DrawerPage> createState() => _DrawerPageState();
}

class _DrawerPageState extends State<DrawerPage> {
  static const _cities = [
    '北京',
    '上海',
    '广州',
    '深圳',
    '杭州',
    '南京',
    '成都',
    '重庆',
    '武汉',
    '苏州',
    '厦门',
    '西安',
    '青岛',
    '大连',
    '昆明',
    '长沙',
  ];
  static const _row = Style(
    minHeight: 48,
    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    cursor: SystemMouseCursors.click,
    onHover: Style(bgColor: Color(0xfff3f6fb)),
    onTap: Style(bgColor: Color(0xffe5edfc)),
    onSelected: Style(color: Color(0xff2861dd), fontWeight: .w600),
  );
  String _city = _cities.first;

  Future<void> _open(AxisDirection edge, [DrawerScrollMode mode = .locked]) async {
    final result = await Drawer.show<String>(
      context,
      placement: edge,
      nestedScrollMode: mode,
      style: Style(
        width: edge.isHorizontal ? '82%' : null,
        maxWidth: edge.isHorizontal ? 360 : null,
        height: edge.isVertical ? '60%' : null,
        bgColor: const Color(0xffffffff),
        color: const Color(0xff17253d),
      ),
      child: SafeArea(
        child: Builder(
          builder: (context) => Column(
            children: [
              ListTile(
                title: const Text('选择城市', style: Style(fontWeight: .w600)),
                style: const Style(padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
                trailing: Button(
                  onTap: (_) => Navigator.of(context).pop(),
                  style: const Style(minHeight: 36, color: Color(0xff2861dd)),
                  child: '取消',
                ),
              ),
              const Divider(),
              Expanded(
                child: Scroll(
                  primary: false,
                  children: [
                    for (final city in _cities)
                      ListTile(
                        title: city,
                        style: _row,
                        selected: city == _city,
                        trailing: city == _city ? PlatformIcons.current.check : null,
                        onTap: (_) => Navigator.of(context).pop(city),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && result != null) setState(() => _city = result);
  }

  @override
  Widget build(BuildContext context) => ExamplePage(
    title: '抽屉',
    child: Scroll(
      children: [
        Padding(
          padding: const .all(20),
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: 16,
            children: [
              Text('当前城市 · $_city', style: const .new(fontSize: 18, fontWeight: .w600)),
              ListGroup(
                itemStyle: _row,
                divider: const Divider(),
                children: [
                  for (final edge in AxisDirection.values)
                    ListTile(
                      title: switch (edge) {
                        .left => '从左侧打开',
                        .right => '从右侧打开',
                        .up => '从顶部打开',
                        .down => '从底部打开',
                      },
                      onTap: (_) => _open(edge),
                    ),
                ],
              ),
              const Text('底部抽屉 · 嵌套滚动', style: .new(fontWeight: .w600)),
              const Text('先滚动列表，再拉回顶部，不松手继续下拉。'),
              ListGroup(
                itemStyle: _row,
                divider: const Divider(),
                children: [
                  for (final mode in DrawerScrollMode.values)
                    ListTile(
                      title: switch (mode) {
                        .locked => '松手切换（默认）',
                        .continuous => '双向连续',
                        .expandThenScroll => '仅展开时连续',
                      },
                      onTap: (_) => _open(.down, mode),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
