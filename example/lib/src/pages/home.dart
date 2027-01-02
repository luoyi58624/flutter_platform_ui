import 'package:core_widgets/base_widgets.dart' show AppBar, Scaffold;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../commons/shortcuts/index.dart';
import '../examples/mobile_setting/index.dart';

/// 示例目录，按手机设置页的分组展示原有入口。
class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.onOpenTestPage});

  /// 与右键菜单和全局快捷键共用的跳转命令。
  final VoidCallback onOpenTestPage;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 560;
    MobileSettingTile tile(String title, String route, String component) =>
        .new(title: title, value: wide ? component : null, onTap: () => Navigator.of(context).pushNamed(route));

    return Scaffold(
      style: const .new(bgColor: .new(0xffeeeeee), color: .new(0xff17191e)),
      appBar: AppBar.buildToolbar(
        style: const .new(height: 56, bgColor: .new(0xffffffff), fontSize: 18, fontWeight: .w700),
        scrolledUnderStyle: const .new(
          boxShadow: [.new(color: .new(0x26000000), blurRadius: 3, offset: .new(0, 1))],
        ),
        title: 'Base UI',
        centerTitle: true,
      ),
      body: Center(
        child: SizedBox(
          width: 640,
          child: Scroll(
            padding: const .all(16),
            spacing: 16,
            children: [
              MobileSettingGroup([
                MobileSettingTile(
                  title: '打开测试页面',
                  value: wide ? AppShortcuts.openTestKey.label : null,
                  onTap: onOpenTestPage,
                ),
                tile('组件示例', '/components', 'Button · IconButton · ButtonGroup'),
                tile('大肥鱼 UI', '/dafeiyu-ui', 'Div · 基础组件'),
                tile('鹈鹕骑车', '/pelican-bike', 'Div · SVG · 动画'),
                tile('Div 粒子压测', '/div-particles', '共享运动 · 三种绘制'),
                tile('滚动性能对比', '/scroll-performance', 'Scroll · ListView'),
                tile('IDE 面板', '/ide', 'Div · Split Pane'),
                tile('文本', '/text', 'Text · H1–H6'),
                tile('按钮', '/button', 'Button'),
                tile('右键菜单', '/context-menu', 'ContextMenu'),
              ]),
              MobileSettingGroup([
                tile('抽屉', '/drawer', 'Drawer.show'),
                tile('长文本选中', '/selection', 'SelectionArea'),
                tile('虚拟滚动 - 文本选中', '/virtual-selection', 'VirtualList.builder'),
                tile('RenderBox 事件', '/event', 'Event · EventEngin'),
              ]),
              MobileSettingGroup([
                tile('Style 过渡', '/starting', 'starting · transition · Overlay'),
                tile('下拉刷新', '/refresh', 'Scroll · Refresher'),
                tile('富文本', '/rich-text', 'Text'),
                tile('通用波纹', '/ripple-demo', 'Ripple · 官方 widget'),
              ]),
              MobileSettingGroup([
                tile('编辑器', '/editor', 'Editable'),
                tile('大文本编辑器', '/large-editor', 'SegmentEditable · SegmentDocument'),
                tile('输入框', '/input', 'Input · InputNumber'),
                tile('单选框', '/radio', 'Radio · RadioGroup'),
              ]),
              MobileSettingGroup([
                tile('复选框', '/checkbox', 'Checkbox · CheckboxGroup'),
                tile('开关', '/switch', 'Switch'),
                tile('滑块', '/slider', 'Slider · Slider.range'),
                tile('标签', '/tag', 'Tag · TagGroup'),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
