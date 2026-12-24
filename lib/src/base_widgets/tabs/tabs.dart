import 'dart:math' as math;

import '../../cores/div/index.dart';
import '../../cores/scroll/index.dart';
import '../../official_widgets.dart';
import '../../widgets/model_value.dart';
import '../button_group/button_group.dart';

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
    this.minTabWidth = 80,
    this.maxTabWidth = double.infinity,
    this.minTabHeight = 40,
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

  /// 可用宽度不足以容纳所有最小宽度时，改为横向滚动。
  final double minTabWidth;

  /// 等分和滚动布局下，每项都不超过此宽度。
  final double maxTabWidth;

  /// 页签的最小高度，文字缩放可继续撑高。
  final double minTabHeight;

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
  late final _stripModel = ValueNotifier<T?>(effectiveValue);
  bool _syncing = false, _revealScheduled = false;
  T? _revealValue;
  double? _width;

  @override
  T? get defaultValue => widget.tabs.where((tab) => !tab.disabled).firstOrNull?.value;

  /// 当前显示的业务值；无有效项时为 null。不存在的外部值不会被回写。
  T? get effectiveValue => widget.tabs.any((tab) => tab.value == value) ? value : defaultValue;

  @override
  void didChangeValue(T? previous) {
    _syncStrip();
    _reveal(effectiveValue);
  }

  /// 显式的内部模型避免组内 RadioGroup 意外接管祖先表单字段。
  void _syncStrip() {
    _syncing = true;
    try {
      _stripModel.value = effectiveValue;
    } finally {
      _syncing = false;
    }
  }

  @override
  void didUpdateWidget(Tabs<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final values = widget.tabs.map((t) => t.value).toSet();
    _visited.retainAll(values);
    _anchors.removeWhere((value, _) => !values.contains(value));
    _syncStrip();
    _reveal(effectiveValue);
  }

  void _choose(T? next) {
    if (_syncing || widget.disabled || !widget.tabs.any((t) => t.value == next && !t.disabled)) return;
    setValue(next);
  }

  /// 只揭示横向页签视口，不牵动正文或祖先页面的纵向滚动。
  void _reveal(T? value) {
    _revealValue = value;
    if (_revealScheduled) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      if (!mounted) return;
      final target = _anchors[_revealValue]?.currentContext;
      if (target == null) return;
      final render = target.findRenderObject();
      final scroll = Scrollable.maybeOf(target, axis: .horizontal);
      if (render != null && scroll != null) {
        scroll.position.ensureVisible(
          render,
          duration: MediaQuery.maybeDisableAnimationsOf(context) == true
              ? Duration.zero
              : const Duration(milliseconds: 160),
          alignment: .5,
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
    return Div(
      style: widget.style,
      child: LayoutBuilder(
        builder: (_, bounds) => Column(
          mainAxisSize: .min,
          crossAxisAlignment: bounds.hasBoundedWidth ? .stretch : .start,
          children: [
            Div(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (widget.tabs.isEmpty) return const SizedBox.shrink();
                  if (_width != constraints.maxWidth) {
                    _width = constraints.maxWidth;
                    _reveal(active);
                  }
                  final wide =
                      constraints.hasBoundedWidth && constraints.maxWidth >= widget.tabs.length * widget.minTabWidth;
                  return Scroll.single(
                    primary: false,
                    scrollDirection: .horizontal,
                    child: SizedBox(
                      width: wide ? math.min(constraints.maxWidth, widget.tabs.length * widget.maxTabWidth) : null,
                      child: ButtonGroup<T>.single(
                        semantics: Semantics(container: true, explicitChildNodes: true, role: .tabBar),
                        block: wide,
                        modelValue: _stripModel,
                        onChanged: _choose,
                        disabled: widget.disabled,
                        autofocus: widget.autofocus,
                        items: [
                          for (final tab in widget.tabs)
                            ButtonGroupItem(
                              value: tab.value,
                              child: tab.label,
                              disabled: tab.disabled,
                              semanticLabel: tab.semanticLabel,
                            ),
                        ],
                        itemStyleBuilder: (context, state) {
                          final tab = TabItemState<T>(
                            item: widget.tabs[state.index],
                            index: state.index,
                            selected: state.selected,
                            disabled: state.disabled,
                          );
                          return Style(
                                minWidth: widget.minTabWidth,
                                maxWidth: widget.maxTabWidth,
                                minHeight: widget.minTabHeight,
                                alignment: .center,
                                userSelect: .none,
                              )
                              .merge(widget.tabStyleBuilder?.call(context, tab))
                              .merge(widget.tabStyle)
                              .merge(tab.item.style);
                        },
                        itemBuilder: (context, state, row) {
                          final tab = TabItemState<T>(
                            item: widget.tabs[state.index],
                            index: state.index,
                            selected: state.selected,
                            disabled: state.disabled,
                          );
                          final button = Div(
                            key: row.key,
                            style: row.style,
                            focusNode: row.focusNode,
                            autofocus: row.autofocus,
                            selected: row.selected,
                            disabled: row.disabled,
                            semantics: Semantics(
                              container: true,
                              mergeDescendants: true,
                              role: .tab,
                              selected: row.selected,
                              enabled: !row.disabled,
                              label: tab.item.semanticLabel,
                              onTap: row.semantics!.properties.onTap,
                            ),
                            event: row.event!.copyWith(
                              onFocus: (event) {
                                row.event!.onFocus?.call(event);
                                _reveal(tab.item.value);
                              },
                            ),
                            child: row.child,
                          );
                          return KeyedSubtree(
                            key: _anchors.putIfAbsent(tab.item.value, GlobalKey.new),
                            child: widget.tabBuilder?.call(context, tab, button) ?? button,
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
            Div(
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
            ),
          ],
        ),
      ),
    );
  }
}
