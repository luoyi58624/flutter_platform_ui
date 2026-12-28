import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';

import '../../forms/button_group/button_group.dart';

part 'strip.dart';

/// 页签和正文以唯一业务值关联；正文默认在首次访问时挂载并保留状态。
@immutable
class const TabItem<T>({
  /// 唯一业务值，重排时用于保留标题和正文身份。
  required final T value,

  /// 页签内容，支持文字、图标或自定义组件。
  required final Object label,

  /// 可选正文，仅显示标签栏时可省略。
  final Widget? child,

  /// 禁止用户激活，外部模型仍可选择此页。
  final bool disabled = false,

  /// 纯图标等自定义页签的读屏名称。
  final String? semanticLabel,

  /// 本页签的局部样式，高于共享外观。
  final Style? style,
});

/// 页签当前外观状态，不暴露选择或焦点的内部实现。
@immutable
class const TabItemState<T>({
  /// 当前页签数据。
  required final TabItem<T> item,

  /// 当前阅读顺序索引。
  required final int index,

  /// 是否显示此页正文。
  required final bool selected,

  /// 是否因页签或整个栏禁用而不可激活。
  required final bool disabled,
});

/// 构建页签默认外观，实例 tabStyle 和各项 style 仍可覆盖。
typedef TabStyleBuilder<T> = Style? Function(BuildContext context, TabItemState<T> tab);

/// 装饰已经具有 tab 角色、焦点和事件的行，不另建激活动作。
typedef TabBuilder<T> = Widget Function(BuildContext context, TabItemState<T> tab, Div row);

/// 手动激活的页签：方向键/Home/End 移焦，Enter/空格激活，支持窄屏滚动与 RTL。
///
/// 不隐式绑定表单。未传值时选择首个可用项；外部值不存在时只在界面回退到首个可用项，
/// 不回写模型或发出用户变化通知。正文按自然高度布局，可用 contentStyle 限定视口高度。
class Tabs<T> extends ModelValue<T?> {
  const Tabs({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    required this.tabs,
    this.style,
    this.tabStyle,
    this.contentStyle,
    this.tabStyleBuilder,
    this.tabBuilder,
    this.stripBuilder,
    this.minTabWidth = 80,
    this.maxTabWidth = double.infinity,
    this.minTabHeight = 40,
    this.equalWidth = true,
    this.keepAlive = true,
    this.disabled = false,
    this.autofocus = false,
  }) : assert(minTabWidth > 0 && minTabWidth < double.infinity),
       assert(maxTabWidth >= minTabWidth),
       assert(minTabHeight > 0 && minTabHeight < double.infinity);

  /// 按阅读顺序排列，value 必须唯一。
  final List<TabItem<T>> tabs;

  /// 容器、页签共享外观和正文槽外观。
  final Style? style, tabStyle, contentStyle;

  /// 品牌页签外观与装饰。
  final TabStyleBuilder<T>? tabStyleBuilder;
  final TabBuilder<T>? tabBuilder;

  /// 在横向滚动的标题栏外添加品牌导航按钮或工具栏，不挤占下方正文的宽度。
  /// `strip` 是内置的完整标题栏，调用方应保留它以复用键盘定位和焦点管理。
  final Widget Function(BuildContext context, Widget strip)? stripBuilder;

  /// 可用宽度不足以容纳所有最小宽度时，改为横向滚动。
  final double minTabWidth;

  /// 等分和滚动布局下，每项都不超过此宽度。
  final double maxTabWidth;

  /// 页签的最小高度，文字缩放可继续撑高。
  final double minTabHeight;

  /// 空间足够时均分宽度。关闭后始终按各项内容宽度排布，溢出时仍可滚动和键盘定位。
  final bool equalWidth;

  /// 默认保留访问过的正文，隐藏页不接收焦点/读屏，也不运行动画。
  final bool keepAlive;

  /// 禁用页签切换，不清除当前内容。
  final bool disabled;

  /// 首次展示时聚焦当前可用页签。
  final bool autofocus;

  @override
  TabsState<T> createState() => TabsState<T>();
}

/// 页签模型和正文生命周期。品牌层只替换外观，不接管选择与滚动逻辑。
class TabsState<T> extends State<Tabs<T>> with ModelValueMixin<Tabs<T>, T?> {
  final _visited = <T>{};
  final _anchors = <T, GlobalKey>{};
  // 页签栏只同步当前可见的选择，不让内部单选组接管祖先表单，也不把回退值当作用户提交。
  late final _stripModel = ValueNotifier<T?>(effectiveValue);
  bool _revealScheduled = false;
  T? _revealValue;
  double? _width;

  @override
  T? get defaultValue => widget.tabs.where((tab) => !tab.disabled).firstOrNull?.value;

  /// 当前显示的业务值；无有效项时为 null。不存在的外部值不会被回写。
  T? get effectiveValue => widget.tabs.any((tab) => tab.value == value) ? value : defaultValue;

  @override
  void didChangeValue(T? previous) {
    _stripModel.value = effectiveValue;
    _reveal(effectiveValue);
  }

  @override
  void didUpdateWidget(Tabs<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 只更新正文或刷新外观时，保留用户手动滚到的标题；顺序和选中项变化才重新定位。
    final active = effectiveValue;
    var reposition =
        _stripModel.value != active ||
        widget.tabs.length != oldWidget.tabs.length ||
        widget.equalWidth != oldWidget.equalWidth ||
        widget.minTabWidth != oldWidget.minTabWidth ||
        widget.maxTabWidth != oldWidget.maxTabWidth;
    final values = <T>{};
    for (var i = 0; i < widget.tabs.length; i++) {
      final key = widget.tabs[i].value;
      values.add(key);
      if (!reposition && key != oldWidget.tabs[i].value) reposition = true;
    }
    _visited.retainAll(values);
    _anchors.removeWhere((value, _) => !values.contains(value));
    _stripModel.value = active;
    if (reposition) _reveal(active);
  }

  /// 即使点击的是已显示的回退项，也应提交这次明确的选择。
  void _choose(T next) {
    if (!mounted || widget.disabled || !widget.tabs.any((t) => t.value == next && !t.disabled)) return;
    setValue(next);
  }

  /// 只移动横向栏中被遮挡的部分。已可见的页签不能在指针按下或选中时从指针下滑走。
  void _reveal(T? value) {
    _revealValue = value;
    if (_revealScheduled) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      if (!mounted) return;
      final target = _anchors[_revealValue]?.currentContext;
      if (target == null) return;
      final scroll = ScrollScope.maybeOf(target, axis: .horizontal);
      if (scroll == null || scroll.maxScrollExtent == scroll.minScrollExtent) return;
      final render = target.findRenderObject();
      if (render != null) {
        scroll.ensureVisible(
          render,
          alignment: null,
          duration: MediaQuery.maybeDisableAnimationsOf(context) == true ? .zero : const .new(milliseconds: 160),
        );
      }
    });
  }

  @override
  void dispose() {
    _stripModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.tabs.map((t) => t.value).toSet().length == widget.tabs.length, 'Tabs.tabs 的 value 必须唯一');
    final active = effectiveValue;
    final selected = widget.tabs.where((t) => t.value == active).firstOrNull;
    if (selected != null) _visited.add(selected.value);
    final strip = _buildStrip(active);
    return Div(
      style: widget.style,
      child: LayoutBuilder(
        builder: (context, bounds) => Column(
          mainAxisSize: .min,
          crossAxisAlignment: bounds.hasBoundedWidth ? .stretch : .start,
          children: [widget.stripBuilder?.call(context, strip) ?? strip, _buildPanels(selected)],
        ),
      ),
    );
  }

  /// 隐藏页只保留访问过的内容，暂停计时并排除焦点，不复制页签的业务状态。
  Widget _buildPanels(TabItem<T>? selected) => Div(
    style: widget.contentStyle,
    child: Stack(
      fit: .passthrough,
      children: [
        for (final tab in widget.tabs)
          if (tab.child != null && (tab == selected || widget.keepAlive && _visited.contains(tab.value)))
            Offstage(
              key: ValueKey(tab.value),
              offstage: tab != selected,
              child: TickerMode(
                enabled: tab == selected,
                child: ExcludeFocus(
                  excluding: tab != selected,
                  child: Div(
                    semantics: Semantics(container: true, explicitChildNodes: true, role: .tabPanel),
                    child: tab.child,
                  ),
                ),
              ),
            ),
        if (selected?.child == null) const SizedBox.shrink(),
      ],
    ),
  );
}
