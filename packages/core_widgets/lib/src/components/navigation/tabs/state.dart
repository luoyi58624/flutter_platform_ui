part of 'tabs.dart';

/// 页签模型和正文生命周期。品牌层只替换外观，不接管选择与滚动逻辑。
class TabsState<T> extends State<Tabs<T>> with SingleTickerProviderStateMixin, ModelValueMixin<Tabs<T>, T?> {
  /// 本次构建的页签预设，供平台读取专属配置。
  @protected
  Style get themeData => _themeData;
  late Style _themeData;

  /// 标签宽度和标题行实际使用同一份尺寸。
  late Style _style;

  /// 普通标题的布局要求。各端按需调整字号缩放和尺寸。
  @protected
  Style buildDefaultStyle() => themeData.minWidth == null ? _preset.merge(themeData) : themeData;

  Style get _preset => Components.instance.style.vars![Tokens.tabs]! as Style;

  /// 页签静态样式由主题提供，选中、禁用和拖动进度可由平台差异化处理。
  @protected
  Style buildTabStyle(BuildContext context, TabItemState<T> tab) => const .new();

  /// 在已绑定语义和焦点的标题上附加平台反馈。
  @protected
  Widget buildTab(BuildContext context, TabItemState<T> tab, Div row) => row;

  /// 标题栏外的轨道和导航控件不能挤占正文。
  @protected
  Widget buildStrip(BuildContext context, Widget strip) => strip;

  /// 在滚动视口两侧放置工具，可用 [Scroll.of] 读取行程。
  @protected
  Widget buildViewport(BuildContext context, Widget viewport) => viewport;

  /// 在构建时读取主题，绘制阶段只用缓存的颜色和尺寸。
  @protected
  TabIndicator? buildIndicator(BuildContext context, TabItem<T> active) => widget.indicator;

  /// 宽度足够时是否等分标题栏。
  @protected
  bool get equalWidth => widget.equalWidth ?? true;

  /// 正文槽与页签外观分开计算。
  @protected
  Style? get contentStyle => widget.contentStyle;

  /// 测量、滚动定位和轨道装饰共用同一宽度。
  @protected
  double get minTabWidth =>
      Style.resolveLength(_style.minWidth, _available) ?? Style.resolveLength(_preset.minWidth, _available)!;
  double get _maxTabWidth => Style.resolveLength(_style.maxWidth, _available) ?? .infinity;
  double _available = .infinity;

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
        widget.tabStyle != oldWidget.tabStyle) {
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
    if (!_drivingPage) _scrollToTab(p, follow: true);
    if (moving) return;
    final next = widget.tabs[p.round()].value;
    if (next == effectiveValue) return;
    if (previous != null) {
      receiveValue(next);
    } else {
      setValue(next);
      if (widget.value != null) {
        // 滑动先改变了正文。给父级一帧回传选择，未接受时把停稳的页面对齐到受控值。
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || widget.controller != pages || pages.isScrolling || pages.page != page) return;
          final index = _activeIndex;
          if (index >= 0 && index != p.round()) pages.jumpToPage(index);
        });
        WidgetsBinding.instance.ensureVisualUpdate();
      }
    }
  }

  /// 即使点击的是已显示的回退项，也应提交这次明确的选择。
  void _choose(T next) {
    if (!mounted || widget.disabled || !widget.tabs.any((t) => t.value == next && !t.disabled)) return;
    if (next == value) {
      if (widget.controller?.isScrolling == true) {
        _selectPage();
      } else {
        _reveal(next);
      }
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
      final index = widget.tabs.indexWhere((tab) => tab.value == _revealValue);
      if (index < 0) return;
      final active = _revealValue == effectiveValue;
      if (active && !_drivingPage && widget.controller?.isScrolling == true) return;
      _scrollToTab(index.toDouble(), active: active);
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
    final local = widget.style?.vars?[Tokens.tabs] as Style?;
    final inherited = StyleContext(context).getVar<Style>(Tokens.tabs);
    _themeData = local ?? inherited ?? _preset;
    _style = buildDefaultStyle().merge(widget.tabStyle).resolveEnvironment(context);
    if (selected != null) _visited.add(selected.value);
    final strip = _buildStrip(selected);
    return Div(
      style: local == null ? widget.style : widget.style!.copyWith(vars: {...?widget.style?.vars}..remove(Tokens.tabs)),
      child: LayoutBuilder(
        builder: (context, bounds) => Column(
          mainAxisSize: .min,
          crossAxisAlignment: bounds.hasBoundedWidth ? .stretch : .start,
          children: [buildStrip(context, strip), _buildPanels(selected)],
        ),
      ),
    );
  }

  /// 隐藏页只保留访问过的内容，暂停计时并排除焦点，不复制页签的业务状态。
  Widget _buildPanels(TabItem<T>? selected) => Div(
    style: contentStyle,
    child: Stack(
      fit: .passthrough,
      children: [
        for (final tab in widget.tabs)
          if (tab.child != null && (tab == selected || widget.keepAlive && _visited.contains(tab.value)))
            Visibility(
              key: ValueKey(tab.value),
              visible: tab == selected,
              maintainState: true,
              child: Div(
                semantics: const .new(container: true, explicitChildNodes: true, role: .tabPanel),
                child: tab.child,
              ),
            ),
        if (selected?.child == null) const SizedBox.shrink(),
      ],
    ),
  );
}
