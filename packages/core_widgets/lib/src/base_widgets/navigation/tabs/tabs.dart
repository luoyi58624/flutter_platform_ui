import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';

import '../../forms/button_group/button_group.dart';

part 'strip.dart';
part 'motion.dart';
part 'style.dart';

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

  double? progress,
}) {
  this : progress = progress ?? (selected ? 1.0 : 0.0);

  /// 随指示条移动的选中程度，0 为普通，1 为完全选中。业务选择和读屏仍使用 [selected]。
  final double progress;
}

/// 仅在未提供单项 style 和共享 tabStyle 时构建页签外观。
typedef TabStyleBuilder<T> = Style? Function(BuildContext context, TabItemState<T> tab);

/// 装饰已经具有 tab 角色、焦点和事件的行，不另建激活动作。
typedef TabBuilder<T> = Widget Function(BuildContext context, TabItemState<T> tab, Div row);

/// 在标题栏上绘制一条共享指示器。[bounds] 是随选择或翻页进度插值的实际页签范围。
typedef TabIndicator = void Function(Canvas canvas, Rect bounds);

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
    this.controller,
    this.centerActive = false,
    this.alignment = .centerStart,
    this.indicator,
    this.animationDuration = const .new(milliseconds: 280),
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

  /// 与外部 [PageView] 共用的控制器。第 i 页对应第 i 个标题，模型仍然使用 [TabItem.value]。
  /// 只提供标题时不用设置 [TabItem.child]。控制器由创建方释放。
  final PageDriver? controller;

  /// 激活时尽量把标题滚到可见区域中心。默认只移动被遮挡的部分。
  final bool centerActive;

  /// 标题栏未占满宽度时的对齐方式，方向随文字方向变化。
  final AlignmentDirectional alignment;

  /// 在所有标题上方绘制的指示器。只负责绘制，不接收手势。
  final TabIndicator? indicator;

  /// 点击标题切换指示器和页面的时长。拖动时直接跟随页面，不另做动画。
  final Duration animationDuration;

  /// 品牌在这里解析当前主题下的指示器，避免绘制期间再查找上级样式。
  @protected
  TabIndicator? buildIndicator(BuildContext context, TabItem<T> active) => indicator;

  /// 在滚动视口两侧添加品牌控件。滚动范围改变时重新调用，可用 [Scroll.of] 读取当前范围。
  @protected
  Widget buildViewport(BuildContext context, Widget viewport) => viewport;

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
class TabsState<T> extends State<Tabs<T>> with SingleTickerProviderStateMixin, ModelValueMixin<Tabs<T>, T?> {
  final _visited = <T>{};
  final _anchors = <T, GlobalKey>{};
  final _track = GlobalKey();
  late final AnimationController _position;
  int? _indexBeforeAttach;
  bool _drivingPage = false;
  // 页签栏只同步当前可见的选择，不让内部单选组接管祖先表单，也不把回退值当作用户提交。
  late final _stripModel = ValueNotifier<T?>(effectiveValue);
  bool _revealScheduled = false;
  T? _revealValue;
  ({double viewport, double min, double max})? _range;

  @override
  T? get defaultValue => widget.tabs.where((tab) => !tab.disabled).firstOrNull?.value;

  @override
  T? get initialValue {
    final pages = widget.controller;
    if (pages == null || widget.value != null || widget.modelValue != null || widget.tabs.isEmpty) {
      return super.initialValue;
    }
    final page = pages.page?.round() ?? pages.initialPage;
    return widget.tabs[page.clamp(0, widget.tabs.length - 1)].value;
  }

  @override
  void initState() {
    super.initState();
    _position = .unbounded(vsync: this, value: _activeIndex.toDouble());
    _connectPages();
  }

  /// 当前显示的业务值；无有效项时为 null。不存在的外部值不会被回写。
  T? get effectiveValue => widget.tabs.any((tab) => tab.value == value) ? value : defaultValue;

  @override
  void didChangeValue(T? previous) {
    _stripModel.value = effectiveValue;
    // 页面对齐后提交的值不用再反向发起一次翻页。
    final pages = widget.controller;
    if (pages == null || pages.isScrolling || pages.page?.round() != _activeIndex) _selectPage();
  }

  @override
  void didUpdateWidget(Tabs<T> oldWidget) {
    final changedDriver = widget.controller != oldWidget.controller;
    if (changedDriver) oldWidget.controller?.removeListener(_readPage);
    super.didUpdateWidget(oldWidget);
    if (changedDriver) {
      _drivingPage = false;
      _position.value = _activeIndex.toDouble();
      _connectPages();
    }
    // 只更新正文或刷新外观时，保留用户手动滚到的标题；顺序和选中项变化才重新定位。
    final active = effectiveValue;
    var reordered = widget.tabs.length != oldWidget.tabs.length;
    final values = <T>{};
    for (var i = 0; i < widget.tabs.length; i++) {
      final key = widget.tabs[i].value;
      values.add(key);
      if (!reordered && key != oldWidget.tabs[i].value) reordered = true;
    }
    _visited.retainAll(values);
    _anchors.removeWhere((value, _) => !values.contains(value));
    if (reordered || _stripModel.value != active) {
      _stripModel.value = active;
      _selectPage(jump: true);
    } else if (widget.centerActive != oldWidget.centerActive ||
        widget.equalWidth != oldWidget.equalWidth ||
        widget.minTabWidth != oldWidget.minTabWidth ||
        widget.maxTabWidth != oldWidget.maxTabWidth) {
      _reveal(active);
    }
  }

  /// 拖动时标题和指示条共享进度。停稳后才提交一次，跨多页时不逐个激活途经项。
  void _readPage() {
    final pages = widget.controller;
    if (pages == null) return;
    final page = pages.page;
    if (page == null || widget.tabs.isEmpty) return;
    final previous = _indexBeforeAttach;
    _indexBeforeAttach = null;
    if (previous != null) {
      final index = _activeIndex;
      // 显式选中值或正文就绪前做出的选择优先，否则沿用 PageView 恢复的页码。
      final explicit = widget.modelValue != null || widget.value != null || index != previous;
      if (explicit && index >= 0 && page != index) {
        pages.jumpToPage(index);
        return;
      }
    }
    final p = page.clamp(0.0, (widget.tabs.length - 1).toDouble());
    _position.value = p;
    // 主动点标题时，从用户当前滚到的位置揭示目标，不能在第一帧跳回旧页。
    final moving = pages.isScrolling;
    if (!moving) _drivingPage = false;
    if (!_drivingPage) _followPage(p);
    if (moving) return;
    final next = widget.tabs[p.round()].value;
    if (next == effectiveValue) return;
    if (previous != null) {
      receiveValue(next);
    } else {
      setValue(next);
    }
  }

  /// 即使点击的是已显示的回退项，也应提交这次明确的选择。
  void _choose(T next) {
    if (!mounted || widget.disabled || !widget.tabs.any((t) => t.value == next && !t.disabled)) return;
    if (next == value) {
      if (widget.centerActive || widget.controller?.isScrolling == true) _selectPage();
    } else {
      setValue(next);
    }
  }

  /// 焦点移动只揭示标题；显式开启居中后也只对激活项居中。
  void _reveal(T? value) {
    _revealValue = value;
    if (_revealScheduled) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      if (!mounted) return;
      final target = _anchors[_revealValue]?.currentContext;
      if (target == null) return;
      final scroll = Scroll.maybeOf(target, axis: .horizontal);
      final center = widget.centerActive && _revealValue == effectiveValue;
      if (!_drivingPage && widget.controller?.isScrolling == true && _revealValue == effectiveValue) return;
      scroll?.ensureVisible(
        target,
        alignment: center ? .5 : null,
        duration: _duration == Duration.zero
            ? .zero
            : center
            ? _duration
            : const .new(milliseconds: 160),
      );
    });
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_readPage);
    _position.dispose();
    _stripModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.tabs.map((t) => t.value).toSet().length == widget.tabs.length, 'Tabs.tabs 的 value 必须唯一');
    final active = effectiveValue;
    final selected = widget.tabs.where((t) => t.value == active).firstOrNull;
    if (selected != null) _visited.add(selected.value);
    final strip = _buildStrip(selected);
    return Div(
      style: widget.style ?? StyleContext(context).getStyle(Tokens.tabs),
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
