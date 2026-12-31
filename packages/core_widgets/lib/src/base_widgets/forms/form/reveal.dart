part of 'form.dart';

/// 只为显式提交失败的表单创建一个定位器。Scaffold 可消费键盘 inset，表单
/// 无法只靠 MediaQuery 感知视口缩小；只在首错持焦期间监听外部尺寸变化。
final class _FormReveal with WidgetsBindingObserver {
  State? control;
  _FormItemState? item;
  FocusNode? _focus;
  bool _scheduled = false;

  /// 未显示的路由或页签只保留校验结果。普通长列表的离屏字段则需要滚入视口，
  /// 因而不能用是否命中、是否被裁剪，或是否暂停动画来决定能否定位。
  static bool canPresent(State field) {
    if (!field.mounted) return false;
    // 内嵌 Navigator 的栈顶不一定是应用当前页，父路由也可能已被覆盖。
    var route = ModalRoute.of(field.context);
    while (route != null) {
      if (!route.isCurrent) return false;
      final navigator = route.navigator;
      route = navigator == null ? null : ModalRoute.of(navigator.context);
    }
    var child = field.context.findRenderObject();
    if (child == null || !child.attached || !PageView.isCurrent(child)) return false;
    for (var parent = child.parent; parent != null; parent = parent.parent) {
      if (parent is RenderOffstage && parent.offstage) return false;
      if (parent is RenderIndexedStack) {
        final index = parent.index;
        if (index == null) return false;
        var selected = parent.firstChild;
        for (var i = 0; i < index && selected != null; i++) {
          selected = parent.childAfter(selected);
        }
        if (child != selected) return false;
      }
      // PageView 预加载或露出相邻页时，按分页自身的 onPageChanged 口径
      // 识别当前页。不能只检查相交，也不能把普通 Sliver 列表误判成分页。
      if (parent is RenderSliverFillViewport && child is RenderBox) {
        if (RenderAbstractViewport.maybeOf(parent) case RenderViewportBase(:final PageMetrics offset)) {
          if (!offset.hasPixels || !offset.hasContentDimensions || !offset.hasViewportDimension) return false;
          if (offset.page?.round() != parent.indexOf(child)) return false;
        }
      }
      child = parent;
    }
    return true;
  }

  void show(State field) {
    control = field;
    item = field.context.findAncestorStateOfType<_FormItemState>();
    if (field case FormEditor editor) {
      editor.focusFormError();
    } else {
      _focusField(field);
    }
    _schedule();
  }

  /// 按挂载的控件判断归属，不把同名字段或同一个表单项的兄弟控件当作目标。
  bool _owns(State field, FocusNode node) {
    final context = node.context;
    if (context == null || !context.mounted) return false;
    if (context == field.context) return true;
    var found = false;
    context.visitAncestorElements((ancestor) {
      found = ancestor == field.context;
      return !found;
    });
    return found;
  }

  /// 分组的焦点在可用选项上。组合控件的辅助键可能比主操作先被遍历，
  /// 因而沿焦点树向上找出控件自身的可遍历节点，不跨越组的边界。
  void _focusField(State field) {
    final primary = FocusManager.instance.primaryFocus;
    final scope = FocusScope.of(field.context, createDependency: false);
    final child = primary != null && _owns(field, primary)
        ? primary
        : scope.traversalDescendants
              .where((node) => node is! FocusScopeNode && _owns(field, node) && FocusUtil.canRestoreFocus(node))
              .firstOrNull;
    if (child == null) return;
    var target = child;
    for (final parent in child.ancestors) {
      if (parent is FocusScopeNode || !_owns(field, parent)) break;
      if (!parent.skipTraversal && parent.canRequestFocus) target = parent;
    }
    if (target.hasPrimaryFocus) return;
    // Enter/空格本身不是遍历键。仅接续提交按钮上已点亮的键盘焦点环，
    // 鼠标点击或程序化提交仍沿用默认来源。
    final keyboard =
        primary != null &&
        FocusUtil.canRestoreFocus(primary) &&
        DivRenderObserver.from(primary.context?.findRenderObject())?.interaction.focusVisible == true;
    FocusUtil.requestFocus(target, reason: keyboard ? .keyboard : null);
  }

  @override
  void didChangeMetrics() => _schedule();

  @override
  void didChangeTextScaleFactor() => _schedule();

  /// 等错误槽、焦点和滚动范围都更新。多个窗口通知合并为一次，普通滚动不跟随。
  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    final previous = FocusManager.instance.primaryFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      final field = control;
      if (field == null) return;
      // 提交和布局之间可能已经导航、换页，或由另一个表单接管了焦点。
      if (!canPresent(field)) return stop();
      final first = _focus == null;
      if (first) {
        final node = FocusManager.instance.primaryFocus;
        if (node != null && _owns(field, node)) {
          _focus = node..addListener(_onFocus);
          WidgetsBinding.instance.addObserver(this);
        } else if (node != previous) {
          return stop();
        }
      }
      final target = field.context;
      final anchor = item?.mounted == true ? item!.context : null;
      final box = anchor?.findRenderObject();
      final viewport = ScrollScope.maybeOf(target, axis: .vertical);
      if (viewport == null) {
        // 横向分页不是表单的纵向视口，不能只对齐页面而遗漏字段本身。
        target.findRenderObject()?.showOnScreen();
      } else if (box is! RenderBox || !box.hasSize || !_fits(viewport, box.size.height)) {
        // 整项放不下时首先保住控件，余量留给下方的错误而不是上方的标签。
        ScrollScope.reveal(target);
      } else if (first) {
        // 输入框可能马上弹出键盘，先留出下方空间。
        ScrollScope.reveal(anchor!, alignment: field is FormEditor ? 0 : .5);
      } else {
        box.showOnScreen();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// 外层页面可能因软键盘收缩，而内部表单的定高滚动区尺寸不变。
  bool _fits(ScrollHostPosition? view, double height) {
    while (view != null) {
      if (!view.hasDimensions || height > view.viewportDimension) return false;
      view = ScrollScope.maybeOf(view.context, axis: .vertical);
    }
    return true;
  }

  void _onFocus() {
    if (_focus?.hasPrimaryFocus != true) stop();
  }

  void stop() {
    if (_focus != null) {
      WidgetsBinding.instance.removeObserver(this);
      _focus!.removeListener(_onFocus);
      _focus = null;
    }
    control = null;
    item = null;
  }
}
