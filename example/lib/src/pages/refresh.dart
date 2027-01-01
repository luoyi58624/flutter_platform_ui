import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';

/// 使用 M2 预设的滚动条和下拉刷新器，每次刷新后在顶部插入一条记录。
class RefreshPage extends StatefulWidget {
  const RefreshPage({super.key});

  @override
  State<RefreshPage> createState() => _RefreshPageState();
}

class _RefreshPageState extends State<RefreshPage> {
  final _history = [DateTime.now()];
  bool _bounce = false;

  // 初次进入就能滚动多屏，方便比较列表中段拖动与顶部下拉。
  static const _notes = [
    ('Scroll', '排列一组常驻子项，适合设置页和短列表。'),
    ('Scroll · 单项', '在有限的空间里滚动一整段正文。'),
    ('Scroll · 混排', '将标题、列表和网格放在同一个滚动区域。'),
    ('Refresher', '指定 onRefresh 后自动使用平台默认指示器，也可让多个列表共用同一份外观配置。'),
    ('Scrollbar', '桌面端按下轨道直接定位，按住不放就能继续拖动滑块。'),
    ('ScrollState.showRefresh()', '主动刷新当前列表。刷新中重复调用只发一次请求，closeRefresh() 只收起提示。'),
    ('ScrollState', '读取滚动位置，也可以让列表回到顶部。'),
    ('VirtualList.builder', '按需构建可见区域和缓存区里的列表项。'),
    ('VirtualList.separated', '在相邻条目之间插入分隔线。'),
    ('VirtualList.recycler', '复用结构相同的条目，更新每个位置上的数据。'),
    ('VirtualGrid', '按列排列照片，窗口变宽时可以展示更多列。'),
    ('VirtualMasonry', '让高度不同的卡片优先填入最短的一列。'),
    ('NestedScroll', '让折叠页头和正文依次响应同一次拖动。'),
    ('PageView', '左右翻页，切换不同的内容分区。'),
    ('SelectionArea', '跨多个段落拖选并复制文字。'),
    ('Text', '在一段文字中混排不同样式和行内图标。'),
    ('Editable', '在长文中移动光标、选择和替换内容。'),
    ('Input', '输入搜索词，筛选列表里的记录。'),
    ('Checkbox', '勾选多条记录，一次完成批量操作。'),
    ('Radio', '从多个排序方式中选择一种。'),
    ('Switch', '切换是否接收新消息提醒。'),
    ('Slider', '拖动滑块调整列表中图片的显示尺寸。'),
    ('Tag', '用标签区分内容类型和阅读状态。'),
    ('Drawer', '从侧边打开筛选面板，保留当前浏览位置。'),
    ('ContextMenu', '右键或长按条目，展开可执行的操作。'),
  ];

  Future<void> _refresh() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    if (mounted) setState(() => _history.add(DateTime.now()));
  }

  @override
  Widget build(BuildContext context) {
    final behavior = ScrollConfiguration.of(context);
    final count = _history.length - 1;
    return ExamplePage(
      title: '下拉刷新',
      trailing: Row(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          const Div(style: Style(fontSize: 14), child: '边界回弹'),
          Switch(
            value: _bounce,
            onChanged: (value) => setState(() => _bounce = value),
            style: const Style(
              width: 44,
              height: 26,
              padding: .all(3),
              borderRadius: .all(Radius.circular(13)),
              cursor: SystemMouseCursors.click,
              alignment: Alignment.centerLeft,
              bgColor: Color(0xffa4afc2),
              onSelected: Style(alignment: Alignment.centerRight, bgColor: Color(0xff2861dd)),
              transition: [.all(Duration(milliseconds: 180))],
            ),
            builder: (_, _) => const Div(
              style: Style(width: 20, height: 20, borderRadius: .all(Radius.circular(10)), bgColor: Color(0xffffffff)),
            ),
          ),
        ],
      ),
      child: Scroll(
        physics: _bounce ? .bounce : .clamp,
        onRefresh: _refresh,
        // 仅为示例开启鼠标拖动，桌面端也能下拉刷新和回拉取消。
        scrollBehavior: behavior.copyWith(dragDevices: {...behavior.dragDevices, .mouse}),
        padding: const .all(20),
        spacing: 12,
        children: [
          const Div(
            style: Style(
              padding: EdgeInsets.all(16),
              borderRadius: .all(Radius.circular(12)),
              bgColor: Color(0xffedf3ff),
              color: Color(0xff2756ae),
              lineHeight: 1.5,
            ),
            child: '在列表顶部下拉，达到触发距离后松手刷新，回拉可取消。滚动时观察右侧滑块。滑到底部后，切换「边界回弹」再向上拖动，比较两种手感。',
          ),
          ListTile(
            style: const Style(padding: EdgeInsets.all(8)),
            title: const Div(
              style: Style(fontSize: 17, fontWeight: .w600),
              child: '刷新记录',
            ),
            trailing: Div(
              style: const Style(fontSize: 13, color: Color(0xff63718a)),
              child: '已刷新 $count 次',
            ),
          ),
          for (var i = count; i >= 0; i--)
            ListTile(
              style: const Style(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 12)),
              title: i == 0 ? '首次加载' : '第 $i 次刷新',
              trailing: Div(
                style: const Style(fontSize: 13, color: Color(0xff63718a)),
                child: _history[i].toIso8601String().substring(11, 19),
              ),
            ),
          const Div(
            style: Style(fontSize: 17, fontWeight: .w600, padding: EdgeInsets.all(8)),
            child: '组件速览',
          ),
          ListGroup(
            spacing: 14,
            itemStyle: const .new(padding: .symmetric(horizontal: 8, vertical: 10)),
            children: [
              for (final (index, (name, note)) in _notes.indexed)
                ListTile(
                  leading: Div(
                    style: const .new(
                      width: 36,
                      height: 36,
                      alignment: .center,
                      borderRadius: .all(.circular(10)),
                      bgColor: .new(0xffedf3ff),
                      color: .new(0xff2861dd),
                      fontWeight: .w600,
                    ),
                    child: (index + 1).toString().padLeft(2, '0'),
                  ),
                  title: Div(
                    style: const .new(fontWeight: .w600),
                    child: name,
                  ),
                  subtitle: Div(
                    style: const .new(fontSize: 13, lineHeight: 1.6, color: .new(0xff63718a)),
                    child: note,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
