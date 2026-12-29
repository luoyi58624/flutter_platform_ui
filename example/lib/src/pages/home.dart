import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../commons/shortcuts/index.dart';

/// 示例目录。入口直接用 Div，复用 Button 的键盘激活和无障碍语义。
class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.onOpenTestPage});

  /// 与右键菜单和全局快捷键共用的跳转命令。
  final VoidCallback onOpenTestPage;

  @override
  Widget build(BuildContext context) {
    return Div(
      style: const Style(bgColor: Color(0xfff5f7fb), color: Color(0xff17253d)),
      child: SafeArea(
        child: Center(
          child: SizedBox(
            width: 640,
            child: Scroll.single(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 52),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  const Row(
                    spacing: 12,
                    children: [
                      Icon.svg(
                        '<svg viewBox="0 0 32 32"><path d="M16 13 30 21 16 29 2 21Z" fill="#94baff"/>'
                        '<path d="M16 3 30 11 16 19 2 11Z" fill="#2861dd"/></svg>',
                        size: 36,
                      ),
                      Div(
                        style: Style(fontSize: 28, fontWeight: .w700),
                        child: 'Base UI',
                      ),
                    ],
                  ),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      const Div(
                        style: Style(fontSize: 14, color: Color(0xff63718a)),
                        child: '组件示例',
                      ),
                      Button(
                        onTap: (_) => onOpenTestPage(),
                        style: const Style(
                          color: Color(0xff2861dd),
                          fontSize: 14,
                          cursor: SystemMouseCursors.click,
                          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                          borderRadius: BorderRadius.all(Radius.circular(8)),
                          onHover: Style(bgColor: Color(0xffe6eefe)),
                          onFocusVisible: Style(border: Border.all(borderColor: Color(0xff2861dd))),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 8,
                          children: [
                            const Div(child: '打开测试页面'),
                            Div(
                              style: const Style(
                                fontSize: 12,
                                color: Color(0xff506585),
                                bgColor: Color(0xffffffff),
                                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                border: Border.all(borderColor: Color(0xffd5deed)),
                                borderRadius: BorderRadius.all(Radius.circular(5)),
                              ),
                              child: AppShortcuts.openTestKey.label,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const _Entry(
                    title: '大肥鱼 UI',
                    component: 'Div · 基础组件',
                    route: '/dafeiyu-ui',
                    color: Color(0xffff6b57),
                    path: 'M3 12c4-6 11-6 15 0-4 6-11 6-15 0Z M18 12l4-3v6Z M8 11h.01',
                  ),
                  const _Entry(
                    title: 'IDE 面板',
                    component: 'Div · Split Pane',
                    route: '/ide',
                    color: .new(0xff147c87),
                    path: 'M4 4h16a1 1 0 0 1 1 1v14a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1Z M3 15h18 M9 4v11 M17 4v11',
                  ),
                  const _Entry(
                    title: '按钮',
                    component: 'Button',
                    route: '/button',
                    color: Color(0xff2861dd),
                    path:
                        'M8 12H5a3 3 0 0 1-3-3V7a3 3 0 0 1 3-3h14a3 3 0 0 1 3 3v2a3 3 0 0 1-3 3h-1 M10 9l3 12 2-5 5-2Z',
                  ),
                  const _Entry(
                    title: '右键菜单',
                    component: 'ContextMenu',
                    route: '/context-menu',
                    color: Color(0xff7952c6),
                    path: 'M5 3h14q2 0 2 2v14q0 2-2 2H5q-2 0-2-2V5q0-2 2-2Z M7 8h10 M7 12h10 M7 16h6',
                  ),
                  const _Entry(
                    title: '抽屉',
                    component: 'Drawer.show',
                    route: '/drawer',
                    color: Color(0xff176f8a),
                    path: 'M5 4h14a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2Z M14 4v16 M17 10v4',
                  ),
                  const _Entry(
                    title: '长文本选中',
                    component: 'DocsSelection',
                    route: '/selection',
                    color: Color(0xff087c74),
                    path: 'M3 8V5h12v3 M9 5v14 M6 19h6 M17 4h4 M19 4v16 M17 20h4',
                  ),
                  const _Entry(
                    title: '虚拟滚动 - 文本选中',
                    component: 'VirtualList.builder',
                    route: '/virtual-selection',
                    color: Color(0xffb35a15),
                    path: 'M3 5h10 M3 10h7 M3 15h10 M3 20h7 M19 4v16 M16 7l3-3 3 3 M16 17l3 3 3-3',
                  ),
                  _Entry(
                    title: 'RenderBox 事件',
                    component: 'Event · EventEngin',
                    route: '/event',
                    color: Color(0xff087c74),
                    path: 'M3 5h18v14H3z M9 12h6 M12 9v6',
                  ),
                  const _Entry(
                    title: 'Style 过渡',
                    component: 'starting · transition · Overlay',
                    route: '/starting',
                    color: .new(0xff6952c6),
                    path: 'M4 17h16 M4 21h16 M12 13V3 M7 8l5-5 5 5',
                  ),
                  const _Entry(
                    title: '下拉刷新',
                    component: 'Scroll · Refresher',
                    route: '/refresh',
                    color: Color(0xff2861dd),
                    path: 'M12 3v12 M7 10l5 5 5-5 M4 16v2a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-2',
                  ),
                  const _Entry(
                    title: '富文本',
                    component: 'Text',
                    route: '/rich-text',
                    color: Color(0xffaa426b),
                    path: 'M4 8V4h12v4 M10 4v13 M7 17h6 M4 21h16 M16 17l3-8 3 8 M17 15h4',
                  ),
                  const _Entry(
                    title: '编辑器',
                    component: 'Editable',
                    route: '/editor',
                    color: Color(0xff2756ae),
                    path: 'M13 4H5a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2h13a2 2 0 0 0 2-2v-8 M9 15l1-4 9-9 3 3-9 9-4 1z M17 4l3 3',
                  ),
                  const _Entry(
                    title: '大文本编辑器',
                    component: 'SegmentEditable · SegmentDocument',
                    route: '/large-editor',
                    color: Color(0xff2756ae),
                    path: 'M4 5h16 M4 10h10 M4 15h16 M4 20h7 M17 15l3 3 3-3',
                  ),
                  const _Entry(
                    title: '输入框',
                    component: 'Input · InputNumber',
                    route: '/input',
                    color: Color(0xff087a92),
                    path:
                        'M9 5H5a3 3 0 0 0-3 3v8a3 3 0 0 0 3 3h4 M16 5h3a3 3 0 0 1 3 3v8a3 3 0 0 1-3 3h-3 '
                        'M10 3h5 M12.5 3v18 M10 21h5 M5 12h4',
                  ),
                  const _Entry(
                    title: '单选框',
                    component: 'Radio · RadioGroup',
                    route: '/radio',
                    color: Color(0xff4958c9),
                    path: 'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0 M15 12a3 3 0 1 1-6 0 3 3 0 1 1 6 0',
                  ),
                  const _Entry(
                    title: '复选框',
                    component: 'Checkbox · CheckboxGroup',
                    route: '/checkbox',
                    color: Color(0xff087c74),
                    path: 'M5 3h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2Z M7 12l3 3 7-7',
                  ),
                  const _Entry(
                    title: '开关',
                    component: 'Switch',
                    route: '/switch',
                    color: Color(0xff2460be),
                    path: 'M8 6h8a6 6 0 0 1 0 12H8A6 6 0 0 1 8 6Z M19 12a3 3 0 1 1-6 0 3 3 0 1 1 6 0',
                  ),
                  const _Entry(
                    title: '滑块',
                    component: 'Slider · Slider.range',
                    route: '/slider',
                    color: Color(0xff6542bc),
                    path: 'M3 7h3m6 0h9M3 17h9m6 0h3 M12 7a3 3 0 1 1-6 0 3 3 0 1 1 6 0 M18 17a3 3 0 1 1-6 0 3 3 0 1 1 6 0',
                  ),
                  const _Entry(
                    title: '标签',
                    component: 'Tag · TagGroup',
                    route: '/tag',
                    color: Color(0xffb35a15),
                    path: 'M3 3h9l9 9-9 9-9-9V3Z M9 7.5a1.5 1.5 0 1 1-3 0 1.5 1.5 0 1 1 3 0',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({
    required this.title,
    required this.component,
    required this.route,
    required this.color,
    required this.path,
  });

  final String title, component, route, path;
  final Color color;

  @override
  Widget build(BuildContext context) {
    void open(TapEventDetails _) => Navigator.of(context).pushNamed(route);

    final highlight = Style(
      border: Border.all(borderColor: color),
      iconColor: color,
    );
    return Div(
      style: Style(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        bgColor: const Color(0xffffffff),
        border: const Border.all(borderColor: Color(0xffe2e7ef)),
        borderRadius: BorderRadius.circular(16),
        cursor: SystemMouseCursors.click,
        iconColor: const Color(0xff919eb3),
        onHover: highlight,
        onFocusVisible: highlight,
        onTap: const Style(bgColor: Color(0xffedf2fc)),
      ),
      event: Button.wrapEvent(onTap: open),
      semantics: Button.wrapSemantics(label: title, onTap: open),
      child: Row(
        spacing: 12,
        children: [
          Div(
            style: Style(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              bgColor: color.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon.svg(
              '<svg viewBox="0 0 24 24"><path d="$path" fill="none" stroke="currentColor" '
              'stroke-linecap="round" stroke-linejoin="round" stroke-width="1.7"/></svg>',
              color: color,
              size: 24,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Div(
                  style: const Style(fontSize: 17, fontWeight: .w600),
                  child: title,
                ),
                Div(
                  style: const Style(fontSize: 13, color: Color(0xff65738b)),
                  child: component,
                ),
              ],
            ),
          ),
          const Icon.svg(
            '<svg viewBox="0 0 20 20"><path d="M7 4l6 6-6 6" stroke="currentColor" fill="none" stroke-width="1.8"/></svg>',
            size: 18,
          ),
        ],
      ),
    );
  }
}
