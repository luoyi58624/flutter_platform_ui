import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart' show ModelValue, ModelValueMixin;

import '../../../presentation/page_route/index.dart';
import '../../basic/accessories/index.dart';
import '../../data/list_section/index.dart';
import '../../layout/page_scaffold/index.dart';
import '../../layout/scroll_view/index.dart';
import '../../skin/index.dart';
import '../navigation_bar/index.dart';

/// 侧边栏中的一个目标。用 [value] 表示身份，不依赖顺序或翻译后的名称。
@immutable
class CupertinoSidebarItem<T extends Object> {
  /// 建议使用简短的 [title]，它也是内置详情导航栏的标题。
  const CupertinoSidebarItem({
    required this.value,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.disabled = false,
  });

  /// 在侧边栏中唯一的业务键。
  final T value;

  /// 主标题与可选说明。
  final String title;
  final String? subtitle;

  /// 起始图标与末尾附件，例如 CupertinoBadge。
  final Widget? leading, trailing;

  /// 禁止此目标被选择。
  final bool disabled;
}

/// 独立侧边栏。内部可滚动，放在高度有限的区域。由父级管理当前选择。
/// 导航目标需要直接激活；上下滑动只滚动列表，不会切换目标。
class CupertinoSidebar<T extends Object> extends StatefulWidget {
  /// [selectedValue] 为空时没有高亮行。
  const CupertinoSidebar({
    super.key,
    required this.items,
    required this.onSelected,
    this.selectedValue,
    this.header,
    this.footer,
    this.showChevron = false,
  });

  /// 按显示顺序排列的目标。
  final List<CupertinoSidebarItem<T>> items;

  /// 已选业务键。重新排序不影响选择。
  final T? selectedValue;

  /// 激活可用行时通知，包括重新点击当前行。
  final ValueChanged<T> onSelected;

  /// 可跟随列表滚动的头部和尾部。
  final Widget? header, footer;

  /// 在没有末尾附件的可用行显示导航箭头。
  final bool showChevron;

  @override
  State<CupertinoSidebar<T>> createState() => _SidebarState<T>();
}

class _SidebarState<T extends Object> extends State<CupertinoSidebar<T>> {
  final _scroll = GlobalKey<ScrollState>();
  final _list = UniqueKey();
  final _indices = <T, int>{};
  BuildContext? _current;
  bool _revealScheduled = false;
  int _active = -1;

  @override
  void initState() {
    super.initState();
    _indexItems();
  }

  @override
  void didUpdateWidget(CupertinoSidebar<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _indexItems(previous: oldWidget.selectedValue);
  }

  /// 可见目标只补足遮挡部分，未构建的目标直接按下标定位。普通刷新不抢走用户手动滚动的位置。
  void _indexItems({T? previous}) {
    _indices.clear();
    for (final (index, item) in widget.items.indexed) {
      _indices[item.value] = index;
    }
    assert(_indices.length == widget.items.length, '侧边栏的 value 必须唯一。');
    final index = _indices[widget.selectedValue];
    final active = index == null || widget.items[index].disabled ? -1 : index;
    if (previous == widget.selectedValue && active == _active) return;
    _active = active;
    _current = null;
    if (active < 0 || _revealScheduled) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      if (!mounted || _active < 0) return;
      final scroll = _scroll.currentState;
      final target = _current;
      _current = null;
      if (target != null && target.mounted) {
        scroll?.ensureVisible(target);
      } else {
        scroll?.jumpToIndex(_active, listKey: _list, alignment: .5);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final vars = Div.of(context);
    final contrast = MediaQuery.maybeHighContrastOf(context) == true;
    final tint = vars.primary;
    return CupertinoScrollView(
      scrollKey: _scroll,
      primary: false,
      padding: const .fromLTRB(10, 8, 10, 16),
      spacing: 4,
      children: [
        ?widget.header,
        VirtualList.builder(
          key: _list,
          itemCount: widget.items.length,
          spacing: 4,
          findChildIndexCallback: (key) => key is ValueKey<T> ? _indices[key.value] : null,
          itemBuilder: (_, index) {
            final item = widget.items[index];
            return Builder(
              key: ValueKey<T>(item.value),
              builder: (context) {
                if (_revealScheduled && index == _active) _current = context;
                return CupertinoListTile(
                  title: Div(
                    style: const .new(maxLines: 1, textOverflow: .ellipsis),
                    child: item.title,
                  ),
                  subtitle: item.subtitle,
                  leading: item.leading,
                  trailing: item.trailing,
                  selected: index == _active,
                  disabled: item.disabled,
                  showChevron: widget.showChevron && !item.disabled,
                  onTap: (_) => widget.onSelected(item.value),
                  style: .new(
                    borderRadius: .circular(skin.sidebarRadius),
                    iconColor: tint,
                    padding: .symmetric(horizontal: 14, vertical: item.subtitle == null ? 0 : 8),
                    onSelected: .new(
                      bgColor: tint.withValues(
                        alpha: contrast
                            ? .26
                            : vars.isDark
                            ? .23
                            : .13,
                      ),
                      color: contrast ? vars.textColor : tint,
                      fontWeight: .w600,
                    ),
                  ),
                );
              },
            );
          },
        ),
        ?widget.footer,
      ],
    );
  }
}

/// 自适应主从导航。宽屏并列展示侧边栏与详情；窄屏使用独立的 iOS 页面栈。
///
/// [value] 和 [modelValue] 二选一，空值表示未选择。窄屏返回时清空选择，
/// 调整窗口宽度、横竖屏切换、重排或修改标题均保留同一目标的编辑状态。
class CupertinoNavigationSplitView<T extends Object> extends ModelValue<T?> {
  /// [detailBuilder] 构建导航栏下方的正文；没有目标、目标被禁用时不调用。
  const CupertinoNavigationSplitView({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    required this.items,
    required this.detailBuilder,
    this.sidebarTitle = '浏览',
    this.sidebarHeader,
    this.sidebarFooter,
    this.placeholder = const SizedBox.shrink(),
    this.sidebarWidth = 292,
    this.breakpoint = 680,
    this.backButtonLabel = '返回',
  }) : assert(sidebarWidth > 0 && sidebarWidth < double.infinity),
       assert(breakpoint > 0 && breakpoint < double.infinity);

  /// 每个目标使用唯一的业务键。移除或禁用选中项时不自动选择其他项，也不改写外部模型。
  final List<CupertinoSidebarItem<T>> items;

  /// 打开目标时才构建。切换到不同目标会创建新的详情子树。
  final Widget Function(BuildContext context, T value) detailBuilder;

  /// 列表导航栏标题、列表前后的可选内容。
  final String sidebarTitle;
  final Widget? sidebarHeader, sidebarFooter;

  /// 宽屏中还未选中可用目标时的详情区。
  final Widget placeholder;

  /// 宽屏侧边栏的期望宽度，最多使用可用宽度的 45%。
  final double sidebarWidth;

  /// 根据父级约束而非屏幕宽度判断。可用宽度小于此值时改为单栏。
  final double breakpoint;

  /// 窄屏详情页返回按钮的读屏文案。
  final String backButtonLabel;

  @override
  State<CupertinoNavigationSplitView<T>> createState() => _SplitState<T>();
}

class _SplitState<T extends Object> extends State<CupertinoNavigationSplitView<T>>
    with ModelValueMixin<CupertinoNavigationSplitView<T>, T?> {
  final _navigator = GlobalKey<NavigatorState>();
  final _sidebar = GlobalKey();
  T? _shown;
  GlobalKey? _detail;

  @override
  void didUpdateWidget(CupertinoNavigationSplitView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.modelValue == null && widget.value == null && oldWidget.value != null) receiveValue(null);
  }

  /// 一次展示对应一把身份键。窗口折叠时移动原子树；换目标后，旧路由的退场不能清空新值。
  CupertinoSidebarItem<T>? _resolve() {
    final current = widget.items.where((item) => !item.disabled && item.value == value).firstOrNull;
    if (current?.value != _shown) {
      _shown = current?.value;
      _detail = current == null ? null : GlobalKey();
    }
    return current;
  }

  @override
  Widget build(BuildContext context) {
    final current = _resolve();
    final active = TickerMode.valuesOf(context).enabled;
    final vars = Div.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final compact = width < widget.breakpoint;
        final sidebar = CupertinoPageScaffold(
          backgroundColor: compact ? null : vars.cardColor,
          navigationBar: CupertinoNavigationBar(middle: widget.sidebarTitle, automaticallyImplyLeading: false),
          child: CupertinoSidebar<T>(
            key: _sidebar,
            items: widget.items,
            selectedValue: current?.value,
            onSelected: setValue,
            header: widget.sidebarHeader,
            footer: widget.sidebarFooter,
            showChevron: compact,
          ),
        );
        final detail = current == null
            ? null
            : CupertinoPageScaffold(
                navigationBar: CupertinoNavigationBar(
                  middle: current.title,
                  automaticallyImplyLeading: compact,
                  backButtonLabel: widget.backButtonLabel,
                ),
                child: Builder(key: _detail, builder: (context) => widget.detailBuilder(context, current.value)),
              );
        if (compact) {
          return NavigatorPopHandler<Object?>(
            enabled: active,
            onPopWithResult: (result) {
              if (active) _navigator.currentState?.maybePop(result);
            },
            child: Navigator(
              key: _navigator,
              pages: [
                CupertinoPage<void>(key: const ValueKey('sidebar'), title: widget.sidebarTitle, child: sidebar),
                if (detail != null) CupertinoPage<void>(key: ObjectKey(_detail), title: current!.title, child: detail),
              ],
              onDidRemovePage: (page) {
                if (mounted && _detail != null && page.key == ObjectKey(_detail) && _shown == value) setValue(null);
              },
            ),
          );
        }
        // 只把左右安全区分给实际贴着屏幕边缘的那一栏，中线两侧不重复留白。
        final rtl = Directionality.of(context) == .rtl;
        return Row(
          crossAxisAlignment: .stretch,
          children: [
            SizedBox(
              width: math.min(widget.sidebarWidth, width * .45),
              child: MediaQuery.removePadding(context: context, removeLeft: rtl, removeRight: !rtl, child: sidebar),
            ),
            const CupertinoDivider(vertical: true),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeLeft: !rtl,
                removeRight: rtl,
                child: detail ?? CupertinoPageScaffold(child: widget.placeholder),
              ),
            ),
          ],
        );
      },
    );
  }
}
