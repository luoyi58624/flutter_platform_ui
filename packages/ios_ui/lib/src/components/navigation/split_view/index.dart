import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show AppBar, Scaffold, TokenExt, Divider, ListTile;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart' show ModelValue, ModelValueMixin;

import '../../../presentation/page_route/index.dart';

import '../../layout/scroll_view/index.dart';
import '../../skin/index.dart';

/// 侧边栏中的一个目标。用 [value] 表示身份，不依赖顺序或翻译后的名称。
///
/// 建议使用简短的 [title]，它也是内置详情导航栏的标题。
@immutable
class const IosSidebarItem<T extends Object>({
  /// 在侧边栏中唯一的业务键。
  required final T value,

  /// 主标题与可选说明。
  required final String title,
  final String? subtitle,

  /// 起始图标与末尾附件，例如 Badge。
  final Widget? leading,
  final Widget? trailing,

  /// 禁止此目标被选择。
  final bool disabled = false,
});

/// 自适应主从导航。宽屏并列展示侧边栏与详情；窄屏使用独立的 iOS 页面栈。
///
/// [value] 和 [modelValue] 二选一，空值表示未选择。窄屏返回时清空选择，
/// 调整窗口宽度、横竖屏切换、重排或修改标题均保留同一目标的编辑状态。
///
/// [detailBuilder] 构建导航栏下方的正文；没有目标、目标被禁用时不调用。
class const IosNavigationSplitView<T extends Object>({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 每个目标使用唯一的业务键。移除或禁用选中项时不自动选择其他项，也不改写外部模型。
  required final List<IosSidebarItem<T>> items,

  /// 打开目标时才构建。切换到不同目标会创建新的详情子树。
  required final Widget Function(BuildContext context, T value) detailBuilder,

  /// 列表导航栏标题、列表前后的可选内容。
  final String sidebarTitle = '浏览',
  final Widget? sidebarHeader,
  final Widget? sidebarFooter,

  /// 宽屏中还未选中可用目标时的详情区。
  final Widget placeholder = const SizedBox.shrink(),

  /// 宽屏侧边栏的期望宽度，最多使用可用宽度的 45%。
  final double sidebarWidth = 292,

  /// 根据父级约束而非屏幕宽度判断。可用宽度小于此值时改为单栏。
  final double breakpoint = 680,
}) extends ModelValue<T?> {
  this
    : assert(sidebarWidth > 0 && sidebarWidth < double.infinity),
      assert(breakpoint > 0 && breakpoint < double.infinity);

  @override
  State<IosNavigationSplitView<T>> createState() => _SplitState<T>();
}

class _SplitState<T extends Object> extends State<IosNavigationSplitView<T>>
    with ModelValueMixin<IosNavigationSplitView<T>, T?> {
  final _navigator = GlobalKey<NavigatorState>();
  T? _shown;
  GlobalKey? _detail;

  @override
  void didUpdateWidget(IosNavigationSplitView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.modelValue == null && widget.value == null && oldWidget.value != null) receiveValue(null);
  }

  final _scroll = GlobalKey<ScrollState>();
  final _list = UniqueKey();
  final _indices = <T, int>{};
  BuildContext? _current;
  bool _revealScheduled = false;
  int _active = -1;

  /// 只索引一遍。无效值没有详情，外部选择不被回写；同一目标重排时复用原编辑子树。
  IosSidebarItem<T>? _resolve() {
    _indices.clear();
    for (final (index, item) in widget.items.indexed) {
      _indices[item.value] = index;
    }
    assert(_indices.length == widget.items.length, '侧边栏的 value 必须唯一。');
    final index = _indices[value];
    final item = index == null || widget.items[index].disabled ? null : widget.items[index];
    final active = item == null ? -1 : index!;
    if (item?.value == _shown && active == _active) return item;
    if (item?.value != _shown) {
      _shown = item?.value;
      _detail = item == null ? null : GlobalKey();
    }
    _active = active;
    _current = null;
    if (active < 0 || _revealScheduled) return item;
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
    return item;
  }

  Widget _sidebar(BuildContext context, bool compact) {
    final skin = ControlSkin.of(context);
    final vars = Div.of(context);
    final contrast = MediaQuery.maybeHighContrastOf(context) == true;
    final tint = vars.primary;
    final selected = tint.withValues(alpha: contrast ? .26 : (vars.isDark ? .23 : .13));
    final ink = contrast ? vars.textColor : tint;
    return IosScrollView(
      scrollKey: _scroll,
      primary: false,
      padding: const .fromLTRB(10, 8, 10, 16),
      spacing: 4,
      children: [
        ?widget.sidebarHeader,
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
                return ListTile(
                  title: Div(
                    style: const .new(maxLines: 1, textOverflow: .ellipsis),
                    child: item.title,
                  ),
                  subtitle: item.subtitle,
                  leading: item.leading,
                  trailing: item.trailing ?? (compact && !item.disabled ? null : const SizedBox.shrink()),
                  selected: index == _active,
                  disabled: item.disabled,
                  onTap: (_) => setValue(item.value),
                  style: .new(
                    borderRadius: .circular(skin.sidebarRadius),
                    iconColor: tint,
                    padding: .symmetric(horizontal: 14, vertical: item.subtitle == null ? 0 : 8),
                    onSelected: .new(bgColor: selected, color: ink, fontWeight: .w600),
                  ),
                );
              },
            );
          },
        ),
        ?widget.sidebarFooter,
      ],
    );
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
        final sidebar = Scaffold(
          style: compact ? null : .new(bgColor: vars.cardColor),
          appBar: AppBar.buildToolbar(title: widget.sidebarTitle, automaticallyImplyLeading: false),
          body: _sidebar(context, compact),
        );
        final detail = current == null
            ? null
            : Scaffold(
                appBar: AppBar.buildToolbar(title: current.title, automaticallyImplyLeading: compact),
                body: Builder(key: _detail, builder: (context) => widget.detailBuilder(context, current.value)),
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
                IosPage<void>(key: const ValueKey('sidebar'), title: widget.sidebarTitle, child: sidebar),
                if (detail != null) IosPage<void>(key: ObjectKey(_detail), title: current!.title, child: detail),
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
            const Divider(vertical: true),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeLeft: !rtl,
                removeRight: rtl,
                child: detail ?? Scaffold(body: widget.placeholder),
              ),
            ),
          ],
        );
      },
    );
  }
}
