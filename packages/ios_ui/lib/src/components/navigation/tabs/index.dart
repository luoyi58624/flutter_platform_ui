import 'package:core_widgets/base_widgets.dart' show TabItem, Tabs;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../app/index.dart';
import '../../skin/selection/index.dart';

/// 页内标签与正文。复用 [Tabs] 的焦点、读屏、滚动定位及按需保活，不建立新的导航栈。
///
/// 所有标题能排下时可以按住滑选，只有松手才切换正文。宽度不够时把横向手势交还给
/// 可滚动的标题栏，避免为了查看屏外标题而意外切页。
class CupertinoTabs<T extends Object> extends StatelessWidget {
  /// 每个 [TabItem] 通过唯一业务值关联标题与内容。未指定选项时显示首个可用项。
  const CupertinoTabs({
    super.key,
    required this.tabs,
    this.value,
    this.modelValue,
    this.onChanged,
    this.followFinger = true,
    this.keepAlive = true,
    this.disabled = false,
    this.autofocus = false,
    this.minTabWidth = 68,
    this.style,
    this.contentStyle,
  }) : assert(value == null || modelValue == null),
       assert(minTabWidth > 0 && minTabWidth < double.infinity);

  /// 标签定义。纯图标标题请提供 semanticLabel；省略 child 可只展示标题栏。
  final List<TabItem<T>> tabs;

  /// 初始业务值。配合外部状态传入最新值，与 [modelValue] 二选一。
  final T? value;

  /// 外部模型。不存在的业务值只使界面回退，不会被自动改写。
  final ValueNotifier<T?>? modelValue;

  /// 用户提交选择或外部修改 [modelValue] 后通知，滑动预览期间不触发。
  final ValueChanged<T?>? onChanged;

  /// 固定栏移出后仍跟随横坐标并允许松手切换。关闭后必须在有效项上松手。
  final bool followFinger;

  /// 按需创建各页；默认保留访问过的页，隐藏页暂停动画并退出焦点遍历。
  final bool keepAlive;

  /// 禁止用户切换，不影响外部更新。
  final bool disabled;

  /// 挂载时聚焦当前页签或首个可用项。
  final bool autofocus;

  /// 每个标题的最小宽度。文字放大时也会提前切换到滚动布局。
  final double minTabWidth;

  /// 包裹标题和正文的样式，以及单独的正文样式。
  final Style? style, contentStyle;

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final modern = CupertinoComponents.of(context).version == .ios26;
    final motion = modern && MediaQuery.maybeDisableAnimationsOf(context) != true;
    final minimum = minTabWidth * (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, double.infinity);
    final inset = modern ? 4.0 : 2.0;
    final color = vars.textColor;
    final selected = Color(vars.isDark ? 0xff636366 : 0xffffffff);
    final rail = Style(
      padding: .all(inset),
      borderRadius: .circular(modern ? 999 : 10),
      bgColor: .new(vars.isDark ? 0xff2c2c2e : 0xffefeff0),
    );
    return Div(
      style: style,
      child: LayoutBuilder(
        builder: (_, constraints) {
          final fixed = constraints.hasBoundedWidth && constraints.maxWidth - 2 * inset >= tabs.length * minimum;
          return Tabs<T>(
            tabs: tabs,
            value: value,
            modelValue: modelValue,
            onChanged: onChanged,
            disabled: disabled,
            autofocus: autofocus,
            keepAlive: keepAlive,
            contentStyle: contentStyle,
            minTabWidth: minimum,
            minTabHeight: modern ? 36 : 32,
            equalWidth: fixed,
            tabStyleBuilder: (_, tab) => .new(
              padding: const .symmetric(horizontal: 8, vertical: 6),
              borderRadius: .circular(modern ? 999 : 8),
              color: color,
              iconColor: color,
              iconSize: 17,
              fontSize: 14,
              maxLines: 1,
              textOverflow: .ellipsis,
              fontWeight: tab.selected ? .w600 : .w500,
              bgColor: !fixed && tab.selected ? selected : null,
              cursor: tab.disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
              onTap: .new(opacity: modern ? 1 : .65, transform: motion ? .scale(1.04) : null),
              onDisabled: const .new(opacity: .36),
              onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -2)),
              transition: motion ? const [.field(.transform, .new(milliseconds: 155), Curves.easeOutBack)] : null,
            ),
            tabBuilder: fixed ? (_, _, row) => GlassSelection.item(row) : null,
            stripBuilder: (_, strip) => tabs.isEmpty
                ? const SizedBox.shrink()
                : Div(
                    style: rail,
                    child: fixed ? GlassSelection(modern: modern, followFinger: followFinger, child: strip) : strip,
                  ),
          );
        },
      ),
    );
  }
}
