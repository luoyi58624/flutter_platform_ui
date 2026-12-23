part of 'index.dart';

/// 两套编辑器共用的 State 基类：持有 [EditBuffer]，处理光标、选区、输入法、键盘、指针和滚动。
///
/// 子类通过 getter 与受保护钩子提供差异：文档实现、输入规则、换行与滚动轴、自然高度、
/// 掩码与行装配、文档选区的参与方式以及编辑后的通知。公开操作（选区、替换、撤销、几何查询）
/// 由本类实现，通过 GlobalKey 拿到子类 State 的调用方只会用到它们。
class ElEditableViewState<W extends ElEditableView> extends State<W>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  static const _defaultCaretColor = Color(0xff000000);

  // --- 钩子 -------------------------------------------------------------

  /// 初始文档，在 initState 中调用一次。
  @protected
  EditableDocument createDocument() => FlatDocument(widget.initialText);

  /// 初始选区，缺省把光标放在文末。
  @protected
  TextSelection initialSelection(EditableDocument document) => TextSelection.collapsed(offset: document.length);

  /// 编辑根视图的外观；padding 固定由正文消费，不缩小滚动条的范围。
  @protected
  ElStyle? get viewStyle => widget.viewStyle;

  /// 占位文字外观，未声明字段沿用正文。
  @protected
  ElStyle? get placeholderStyle => widget.placeholderStyle;

  /// 光标外观，与宿主的缺省光标声明合并。
  @protected
  ElCaretStyle? get caretStyle => widget.caretStyle;

  /// 点击外部失焦的分组。未指定时优先沿用最近的 ElKeepFocus，区域外的编辑器各自成组。
  @protected
  Object? get tapRegionGroupId => widget.tapRegionGroupId;

  /// 文本为空时的占位内容，子类可按组件参数覆写。
  @protected
  String? get placeholder => widget.placeholder;

  /// 是否只读，内核与外壳共同读取；宿主按其公开参数覆写。
  bool get readOnly => widget.readOnly;

  /// 首次挂载是否请求焦点和键盘。
  @protected
  bool get autofocus => widget.autofocus;

  /// 失焦后是否保留选区绘制。
  @protected
  bool get retainSelectionOnBlur => widget.retainSelectionOnBlur;

  /// 是否绘制输入法组字下划线。
  @protected
  bool get composingUnderline => widget.composingUnderline;

  /// 正文滚动物理策略。
  @protected
  ScrollPhysics? get scrollPhysics => widget.scrollPhysics;

  /// 宿主的输入法配置；null 时沿用组件与内核缺省值。
  @protected
  TextInputConfiguration? get inputConfiguration => widget.inputConfiguration;

  /// 纵向拖动自动滚动感应带，0 表示从视口边缘启动。
  @protected
  double get verticalAutoScrollBeltExtent => 0;

  /// 横向拖动自动滚动感应带。
  @protected
  double get horizontalAutoScrollBeltExtent => ElSelectionAutoScrollConfig.defaultHorizontalBeltExtent;

  /// 是否允许用户交互选择文字。
  @protected
  bool get enableInteractiveSelection => widget.enableInteractiveSelection;

  /// 换行被选中时是否将选区铺到行末。
  @protected
  bool get selectionExtendToLineEnd => widget.selectionExtendToLineEnd;

  /// 编辑选区的连续轮廓圆角半径，单位为逻辑像素；缺省为 0，由宿主覆写。
  @protected
  double get selectionRadius => widget.selectionRadius;

  /// 句柄颜色；null 时跟随解析后的光标颜色。
  @protected
  Color? get selectionHandleColor => widget.selectionHandleColor;

  /// 是否允许平台选区控件构建句柄；具体显隐由平台及当前交互状态决定。
  @protected
  bool get enabledSelectionHandles => widget.enabledSelectionHandles;

  /// 是否允许平台选区控件构建放大镜。
  @protected
  bool get enabledMagnifier => widget.enabledMagnifier;

  /// 是否允许平台选区控件构建触摸菜单。
  @protected
  bool get enabledSelectionToolbar => widget.enabledSelectionToolbar;

  /// 是否允许平台选区控件构建右键菜单。
  @protected
  bool get enabledContextMenu => widget.enabledContextMenu;

  /// 点击按下前调用；可通过 details.preventDefault() 阻止本阶段的默认动作。
  @protected
  void onTapDown(ElEventDetails details) => widget.onTapDown?.call(details);

  /// 单击默认动作前调用。
  @protected
  void onTap(ElEventDetails details) => widget.onPressed?.call(details);

  /// 双击默认动作前调用。
  @protected
  void onDoubleTap(ElEventDetails details) => widget.onDoubleTap?.call(details);

  /// 长按默认动作前调用；可阻止默认选区处理。
  @protected
  void onLongPress(ElEventDetails details) => widget.onLongPress?.call(details);

  /// 焦点宿主获得焦点时调用。
  @protected
  void onFocus(ElEventDetails details) => widget.onFocus?.call(details);

  /// 焦点宿主失去焦点时调用。
  @protected
  void onBlur(ElEventDetails details) => widget.onBlur?.call(details);

  /// 默认键盘处理前调用，返回 ignored 时继续执行默认编辑动作。
  @protected
  KeyEventResult onKeyEvent(FocusNode node, KeyEvent event) =>
      widget.onKeyEvent?.call(node, event) ?? KeyEventResult.ignored;

  /// 组字确认后、动作分派与焦点切换前调用。
  @protected
  void onAction(TextInputAction action) => widget.onAction?.call(action);

  /// 是否禁用用户交互；由宿主组件提供，与事件监听分离。
  bool get disabled => widget.disabled;

  /// 编辑组件接收的外部焦点节点。未传时由内核创建并释放。
  @protected
  FocusNode? get focusNode => widget.focusNode;

  /// 组件的光标缺省值，[caretStyle] 合并在其上；仍未声明的字段取 [ElCaretStyle] 文档中的缺省值。
  ///
  /// 缺省在选区中隐藏光标，编辑器等子类可开启活动端光标。
  @protected
  ElCaretStyle get defaultCaretStyle => const ElCaretStyle(showInSelection: false);

  /// 组件的输入法配置缺省值，[inputConfiguration] 优先于它；
  /// 为 null 时按单行/多行使用文本或换行键盘。数字框等子类可以换成自己的键盘。
  @protected
  TextInputConfiguration? get defaultInputConfiguration => null;

  /// 编辑器所在的点击区域分组。外观层把外壳放进同组 `TapRegion`，点击外壳上的按钮不会让编辑器失焦。
  Object get tapRegionGroup => _tapRegionGroup;

  /// 用户输入规则，每次更新组件时重新读取。
  @protected
  EditableInputRules get inputRules => widget.inputRules;

  /// 多行时是否按视口宽度换行；单行始终关闭折行并开启横向滚动轴。
  @protected
  bool get softWrap => !_buffer.singleLine && widget.softWrap;

  /// 纵向滚动控制器；为 null 时内部创建并释放。
  @protected
  ScrollController? get verticalScrollController => widget.verticalScrollController;

  /// 不换行时的横向滚动控制器；为 null 时内部创建并释放。
  @protected
  ScrollController? get horizontalScrollController => widget.horizontalScrollController;

  /// 掩码字符，null 表示显示明文。
  @protected
  String? get obscuringCharacter => widget.obscuringCharacter;

  /// 单行末尾的只读文字。两侧共用同一正文偏移，下游亲和性在文字前，上游在文字后。
  @protected
  String? get trailingText => widget.trailingText;

  /// 按行装配文字呈现，null 时按正文样式原样显示。
  @protected
  EditableSpanBuilder? get spanBuilder => widget.spanBuilder;

  /// 由子类按需提供的行内组件构建规则。
  @protected
  EditableInlineRules get inlineRules => widget.inlineRules ?? const {};

  /// 视口外预排版距离。
  @protected
  double get cacheExtent => widget.cacheExtent;

  /// 参与外层文档选区时是否整体作为一个原子位置；否则按全文偏移逐字参与。
  @protected
  bool get documentAtomic => !readOnly;

  /// 同步给平台输入法的全文范围，缺省取选区与组字附近的窗口：所在行上下各一行，
  /// 最多 32 行、[editableImeMaxCodeUnits] 个字符，边界不切开字素。
  ///
  /// 连接期间正文、选区或组字变化后都会调用，范围或内容变化时内核重新下发平台状态。
  /// 覆写时返回的范围必须包含选区活动端与进行中的组字，边界落在字素边界上。
  @protected
  TextRange imeWindow() => _ime.selectionWindow();

  /// 语义值的长度上限，正文更长时不提供语义值；null 表示不限。
  ///
  /// 缺省 4096：大文档每次修改都要拼出全文交给语义树，代价随文档增长。
  @protected
  int? get semanticValueLimit => widget.semanticValueLimit;

  /// 正文被替换后、通知监听者之前调用，此时选区已更新；文档重置不触发。
  @protected
  void didReplaceText(EditableEdit edit) {}

  /// 正文、选区或组字范围变化后调用，内核自身的同步已完成。
  @protected
  void didChangeEditing() {}

  /// 结束失焦编辑，默认按输入规则确认组字；宿主可覆写本次提交的规整策略。
  ///
  /// 此时 [focused] 已为 false；[didChangeFocus] 仍在组字确认后调用。
  @protected
  void finishEditingOnBlur() => _buffer.finishImeComposition();

  /// 编辑焦点变化后调用，每次变化恰好一次，内核自身的同步已完成；卸载时不调用。
  ///
  /// 编辑焦点指焦点节点持焦且不是只读：只读编辑器可以持焦，但不算获得编辑焦点，
  /// 持焦时切换只读同样会报告。失焦时进行中的组字已经结束并确认，适合在这里做失焦校正。
  @protected
  void didChangeFocus(bool focused) {}

  /// 当前编辑焦点：焦点节点持焦且不是只读。内核更新状态并驱动外壳重建。
  bool get focused => _focused;

  /// 正文实际使用的滚动控制器，单行取横向，其余取纵向。
  ScrollController get scrollController => _buffer.singleLine ? _horizontal : _vertical;

  /// 是否启用滚动条，正文与外壳装配时共同读取。
  @protected
  bool get scrollbars => widget.scrollbars;

  /// 附属槽位承担边缘留白时，扣除正文对应一侧，避免重复。
  @protected
  EdgeInsets resolveContentPadding(EdgeInsets padding) => padding;

  /// 平台动作键（回车或软键盘的完成、前往、搜索、发送等）已执行：组字已确认，[onAction] 已调用，
  /// 随后才按动作切换焦点。多行文本的换行不经过这里。
  @protected
  void didPerformAction(TextInputAction action) {}

  /// 编辑引擎，子类据此实现双向绑定与对外操作。
  @protected
  EditBuffer get buffer => _buffer;

  /// 编辑引擎，仅供测试模拟组字、平台输入和断言撤销分组。
  @visibleForTesting
  EditBuffer get debugBuffer => _buffer;

  /// 最近一次同步给平台输入法的全文范围；未连接时为最后一次连接的范围。
  @visibleForTesting
  TextRange get debugImeWindow =>
      TextRange(start: _ime._windowStart, end: _ime._windowStart + _ime._remote.text.length);

  /// 光标闪烁是否正在计时。
  @visibleForTesting
  bool get debugBlinkActive => _caretBlink.active;

  /// 闪烁的当前不透明度，0 到 1；光标是否绘制另由焦点、可见性与选区决定。
  @visibleForTesting
  double get debugCaretOpacity => _caretBlink.opacity.value;

  /// 绘制光标的叠层，未挂载时为 null。
  @visibleForTesting
  RenderBox? get debugCaretLayer => _caretLayerKey.currentContext?.findRenderObject() as RenderBox?;

  /// 文字未变、[spanBuilder] 的结果可能已变时调用；已排版的行重新装配，仅颜色变化时只重绘。
  @protected
  void markSpansChanged() => _scopeOrNull?.spansChanged();

  /// 换一份文档：清空撤销历史，光标回到开头，进行中的选择与组字随之结束。
  @protected
  void replaceDocument(EditableDocument document) {
    _stopCaretMotion();
    _asyncEditGeneration++;
    _selectionOwnershipGeneration++;
    _selectionSession
      ..syncSelectionOwnership(hasRange: false)
      ..cancel();
    _ime.close();
    _buffer.reset(document);
    _selectionSession
      ..contentChanged()
      ..contextMenuOpen = false;
    if (_focused) _prepareInputConnection();
  }

  // --- 公开操作 ---------------------------------------------------------

  /// 当前全文，包含尚未确认的组字候选；大文档读取会拼接全文。
  String get text => buffer.text;

  /// 当前输入法组字范围，没有组字时为 [TextRange.empty]。
  TextRange get composing => buffer.composing;

  /// 已确认的文本长度，不含组字候选。
  int get committedTextLength => buffer.committedTextLength;

  /// 文本、选区或组字范围任一变化时通知，读取时组装当前值；卸载后不再通知。
  ValueListenable<TextEditingValue> get editingValue => buffer;

  /// 结束连续输入的撤销分组，之后的输入另起一步。
  void closeHistoryRun() => buffer.closeHistoryRun();

  /// 当前选区，折叠选区就是光标。
  TextSelection get selection => _buffer.selection;

  /// 是否有尚未结束的组字。
  bool get isComposing => _buffer.hasActiveImeComposition;

  /// 更新选区，并结束当前组字。
  void setSelection(TextSelection selection) {
    if (_disposed) return;
    selection = _alignInlineSelection(selection);
    _animateStyledCaret(selection);
    _buffer.setSelection(selection);
  }

  /// 选中全部文本。
  void selectAll() {
    if (_disposed) return;
    _buffer.selectAll();
  }

  /// 清空正文，光标回到开头；可通过 [undo] 撤销。
  void clear() => replaceRange(0, _buffer.length, '');

  /// 程序替换指定范围，不经过输入规则；缺省把光标移到插入内容之后。
  ///
  /// [addToHistory] 为 false 时这次修改不可撤销，已有历史随之清空，避免旧记录的坐标失效；
  /// 用于组件自己的收口操作，例如标签输入拆分后清掉分隔符。
  void replaceRange(int start, int end, String text, {TextSelection? selection, bool addToHistory = true}) {
    if (_disposed) return;
    _buffer.replaceRange(start, end, text, selection: selection, addToHistory: addToHistory);
  }

  /// 按用户输入处理文字，执行输入规则，缺省替换当前选区。
  void insertText(String text, {TextRange? range}) {
    if (_disposed) return;
    if (range == null) return _replaceSelection(text);
    _buffer.insertText(text, range: range);
  }

  /// 撤销最近一步，返回是否执行。
  bool undo() => !_disposed && _buffer.undo();

  /// 重做最近一次撤销，返回是否执行。
  bool redo() => !_disposed && _buffer.redo();

  /// 是否可以撤销。
  bool get canUndo => !_disposed && _buffer.canUndo;

  /// 是否可以重做。
  bool get canRedo => !_disposed && _buffer.canRedo;

  /// 光标的全局矩形，尚未排版或光标不在已排版范围时为 null；卸载后不再通知。
  ValueListenable<Rect?> get caretGeometry => _caretGeometry;

  /// 实际行距：已解析绝对行高、行高倍数与字体度量，并已按文字缩放放大；单行定高时为可用高度
  /// （视口高减上下内边距）。首次布局前为 0。
  ///
  /// 读到的总是最近一次布局的结果，在布局中紧接正文之后读取也是本帧的值；
  /// 变化在该帧结束后通知，监听者可以直接 setState。用于让行号等外部装饰与正文逐行对齐。
  ValueListenable<double> get linePitch => _linePitch;

  /// 指定偏移的光标矩形；[global] 为 false 时相对编辑器，所在行尚未排版时为 null。
  Rect? rectAtOffset(int offset, {TextAffinity affinity = TextAffinity.downstream, bool global = false}) {
    final caret = _caretIn(offset, affinity);
    if (caret == null) return null;
    if (global) return _transformCaret(caret, null);
    final box = _box;
    return box == null ? null : _transformCaret(caret, box);
  }

  /// 范围内已排版文字的矩形；[global] 为 false 时相对编辑器。
  List<Rect> rectsForRange(TextRange range, {bool global = false}) {
    final box = _box;
    if (box == null || !range.isValid || range.isCollapsed) return const [];
    final result = <Rect>[];
    for (final line in _mountedLines) {
      final layout = line.lineLayout;
      final from = math.max(range.start, layout.start) - layout.start;
      final to = math.min(range.end, layout.start + layout.text.length) - layout.start;
      if (to <= from) continue;
      final transform = line.getTransformTo(global ? null : box);
      final centered = layout.caretBand != null;
      for (final rect in layout.boxes(from, to)) {
        // 单行定高时字框贴合光标带，输入法组字矩形不随撑高的行盒拉长。
        result.add(MatrixUtils.transformRect(transform, centered ? layout.alignRow(rect) : rect));
      }
    }
    return result;
  }

  /// 由全局坐标命中文本位置；尚未排版时返回光标位置。
  TextPosition positionAtGlobal(Offset position) =>
      _scopeOrNull?.positionAtGlobal(position) ?? TextPosition(offset: _buffer.selection.extentOffset);

  /// 滚动到光标，返回是否完成定位。
  ///
  /// 远处的行先由回收列表定位并排版，再交给官方 showOnScreen 逐层滚动到光标矩形。
  Future<bool> revealCaret() async {
    if (!mounted || !_active) return false;
    final selection = _buffer.selection;
    var caret = _caretIn(selection.extentOffset, selection.affinity);
    if (caret == null) {
      final line = _buffer.lineAtOffset(selection.extentOffset);
      if (!await revealLine(line) || !mounted || !_active) return false;
      caret = _caretIn(_buffer.selection.extentOffset, _buffer.selection.affinity);
      if (caret == null) return false;
    }
    if (_selectionSession.isSelectionDragActive) return false;
    // 内容留白在视口内，显露光标时把它作为安全边界。
    final padding = _scope.contentPadding.value;
    final viewport = _editableLayout?.viewportRect;
    final horizontal = viewport == null || padding.horizontal == 0
        ? 1.0
        : math.min(1.0, math.max(0.0, viewport.width - caret.rect.width) / padding.horizontal);
    final vertical = viewport == null || padding.vertical == 0
        ? 1.0
        : math.min(1.0, math.max(0.0, viewport.height - caret.rect.height) / padding.vertical);
    final handleBottom = _focused && _lastBottomViewInset > 0 ? _selectionHandleBottom : 0.0;
    caret.render.showOnScreen(
      rect: Rect.fromLTRB(
        caret.rect.left - padding.left * horizontal,
        caret.rect.top - padding.top * vertical,
        caret.rect.right + padding.right * horizontal,
        caret.rect.bottom + math.max(padding.bottom * vertical, handleBottom),
      ),
    );
    return true;
  }

  /// 让回收列表把逻辑行 [line] 定位到视口中部并排版，返回是否完成。
  Future<bool> revealLine(int line) {
    if (!mounted || !_active) return Future.value(false);
    return _rows.jumpToIndex(line.clamp(0, _buffer.lineCount - 1), alignment: 0.5);
  }

  // --- 内部状态 ---------------------------------------------------------

  bool get _obscured => obscuringCharacter != null;

  late final EditBuffer _buffer;
  bool _disposed = false;
  final ValueNotifier<Rect?> _caretGeometry = ValueNotifier(null);
  late final _LinePitch _linePitch = _LinePitch(() => _scopeOrNull?.linePitch ?? 0);
  EditableScope? _scopeOrNull;

  EditableScope get _scope => _scopeOrNull!;

  ({int revision, EditableInlineRules rules, List<TextRange> ranges})? _inlineEdits;

  EditableSelectionNavigation get _navigation {
    final scope = _scope, edits = _inlineEdits;
    final pending =
        edits != null && edits.revision == _buffer.docRevision && identical(edits.rules, scope.config.inlineRules)
        ? edits.ranges
        : null;
    return EditableSelectionNavigation(scope, pendingInlineRanges: pending);
  }

  EditableSelectionNavigation? get _inlineNavigation =>
      _scopeOrNull?.config.inlineRules.isNotEmpty == true ? _navigation : null;

  TextSelection _alignInlineSelection(TextSelection selection, {int? previousOffset}) =>
      _inlineNavigation?.alignInlineSelection(selection, previousOffset: previousOffset) ?? selection;

  TextRange _expandInlineRange(TextRange range) => _inlineNavigation?.expandInlineRange(range) ?? range;
  late final _Ime _ime = _Ime(this);
  late final _EditableSelectionBackend _selectionBackend = _EditableSelectionBackend(this);
  late final SelectionSession _selectionSession = SelectionSession(
    _selectionBackend,
    policy: SelectionSessionPolicy(),
    onActivate: _handleSelectionActivation,
  );
  final _rows = ElSliverRecyclerController();
  final _layoutKey = GlobalKey();
  final _verticalScrollbarKey = GlobalKey();
  final _horizontalScrollbarKey = GlobalKey();

  FocusNode? _ownFocusNode;

  FocusNode get _focusNode => focusNode ?? (_ownFocusNode ??= FocusNode(debugLabel: 'ElEditable'));
  late FocusNode _listenedFocusNode;
  Object? _keepFocusGroup;
  ModalRoute<dynamic>? _route;
  ValueListenable<bool>? _backGesture;
  bool _routePopped = false;
  ScrollController? _ownVertical, _ownHorizontal;

  ScrollController get _vertical => verticalScrollController ?? (_ownVertical ??= ScrollController());

  ScrollController get _horizontal => horizontalScrollController ?? (_ownHorizontal ??= ScrollController());

  // 上一次生效的只读与禁用状态，组件更新时据此判断模式切换。
  bool _appliedReadOnly = false;
  bool _appliedDisabled = false;

  bool _focused = false;
  double _lastBottomViewInset = 0;
  late final _CaretBlink _caretBlink = _CaretBlink(vsync: this, hold: () => _caretHeld);

  // 叠层的重绘信号：选区、可见性、样式或行几何变化时通知，闪烁另由不透明度通知。
  final _CaretRepaint _caretRepaint = _CaretRepaint();
  final _caretLayerKey = GlobalKey();
  _ResolvedCaret? _caret;
  bool _tickerEnabled = true;
  bool _appResumed = true;
  final ValueNotifier<Rect?> _animatedCaret = ValueNotifier(null);
  final ValueNotifier<ElTransition?> _chromeTransition = ValueNotifier(null);
  AnimationController? _caretAnimation;
  ({Rect from, Rect to, TextSelection selection, Curve curve})? _caretMotion;
  int _revision = -1;
  int _geometryDocRevision = -1;
  TextSelection? _lastSelection;
  int _selectionOwnershipGeneration = 0;
  bool _revealScheduled = false;
  bool _geometryScheduled = false;
  bool _geometryAfterLayout = false;
  bool _active = true;

  // 禁用或换文档撤销等待中的编辑命令，普通重建与焦点转移不影响它。
  int _asyncEditGeneration = 0;
  bool _selectionResumeScheduled = false;

  // 上下移动时保持的横坐标，其他操作一发生就失效。
  double? _xGoal;
  bool _keepXGoal = false;

  final _editorKey = GlobalKey();
  ElRenderView? _styleSource;

  late ({Color background, Color? foreground}) _selectionColors;

  // 外部触摸是否确认为点击仅影响编辑器焦点，不参与选择手势。
  (int, Offset)? _outsideTouch;
  ({double start, double end}) _selectionHandleBottoms = (start: 0, end: 0);

  double get _selectionHandleBottom => _buffer.selection.extentOffset == _buffer.selection.start
      ? _selectionHandleBottoms.start
      : _selectionHandleBottoms.end;

  // 对象框选等禁选边界内，编辑器只保留落光标和输入，不做拖选和键盘扩选。
  bool _blocked = false;

  bool get _interactive => enableInteractiveSelection && !_blocked;

  // 与官方 EditableText 一致：Web 默认使用浏览器菜单，显式关闭后才使用 Flutter 菜单。
  bool get _useNativeContextMenu => kIsWeb && BrowserContextMenu.enabled;
  bool get _usesDocumentSelection => readOnly && !_useNativeContextMenu;

  bool get _canApplyAsyncEdit => mounted && _active && !readOnly && _selectionBackend.enabled;

  bool get _showInputOnFocus => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => false,
    _ => true,
  };

  // 右键菜单打开时焦点在菜单上，选区仍要显示，用户才看得到菜单作用的范围。
  bool get _selectionShown =>
      !_usesDocumentSelection &&
      !_routePopped &&
      (_focused || _backGesture != null || retainSelectionOnBlur || _selectionSession.contextMenuOpen);

  void _syncSelectionVisible() => _scopeOrNull?.update(selectionVisible: _selectionShown);

  void _syncInputRules() {
    final rules = inputRules;
    // 单行高度同时启用单行输入，排版、键盘与滚动共用这一状态。
    _buffer.configure(
      singleLine: widget.maxLine == 1,
      maxLength: rules.maxLength,
      inputFormatters: rules.inputFormatters,
    );
  }

  @override
  void initState() {
    super.initState();
    final document = createDocument();
    _buffer = EditBuffer(document, selection: initialSelection(document))..onReplaced = _handleReplacement;
    _syncInputRules();
    _buffer.addListener(_handleChanged);
    _revision = _buffer.docRevision;
    _lastSelection = _buffer.selection;
    _appliedReadOnly = readOnly;
    _appliedDisabled = disabled;
    if (!_buffer.selection.isCollapsed) _syncSelectionOwnership(onlyIfVisible: true);
    _selectionSession.addListener(_handleSelectionSessionChanged);
    _listenedFocusNode = _focusNode..addListener(_handleFocusChanged);
    if (autofocus) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _requestKeyboard();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _keepFocusGroup = context.dependOnInheritedWidgetOfExactType<KeepFocusScope>()?.groupId;
    if (_caret case final caret?) _configureBlink(caret);
    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    if (tickerEnabled != _tickerEnabled) {
      _tickerEnabled = tickerEnabled;
      _syncCaretVisibility();
    }
    final route = ModalRoute.of(context);
    if (identical(_route, route)) return;
    if (_backGesture != null) {
      _stopWaitingForBackGesture();
      _selectionSession.hideChrome();
    }
    _route = route;
    _routePopped = false;
  }

  @override
  void didUpdateWidget(covariant W oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncInputRules();
    final focusNodeChanged = !identical(_listenedFocusNode, _focusNode);
    if (focusNodeChanged) {
      _listenedFocusNode.removeListener(_handleFocusChanged);
      _listenedFocusNode = _focusNode..addListener(_handleFocusChanged);
      if (focusNode != null) {
        _ownFocusNode?.dispose();
        _ownFocusNode = null;
      }
    }
    final readOnlyChanged = readOnly != _appliedReadOnly;
    if (readOnlyChanged || disabled != _appliedDisabled) {
      final wasEnabled = !_appliedReadOnly && !_appliedDisabled;
      _appliedReadOnly = readOnly;
      _appliedDisabled = disabled;
      _selectionSession.cancel();
      if (readOnly || disabled) _selectionSession.hideChrome();
      if (wasEnabled && !_selectionBackend.enabled) _asyncEditGeneration++;
      if (wasEnabled != _selectionBackend.enabled) _syncSelectionOwnership(onlyIfVisible: true);
    }
    // 只读编辑器同样可以持焦，只是不连接输入法、不显示光标。
    if (focusNodeChanged || readOnlyChanged) _handleFocusChanged();
    if (_selectionSession.mobileChrome &&
        (!_interactive || !enabledSelectionHandles && !enabledSelectionToolbar && !enabledMagnifier)) {
      _selectionSession.hideChrome();
    }
    _ime.updateConfiguration();
  }

  @override
  void deactivate() {
    _stopCaretMotion();
    _active = false;
    _asyncEditGeneration++;
    _selectionSession.suspend();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    // 元素被移回树（GlobalKey 换父、Overlay 移动）时，正文、选区和撤销历史都随 State 保留。
    _active = true;
    if (_selectionResumeScheduled) return;
    _selectionResumeScheduled = true;
    // State.activate 发生在子节点激活之前，几何依赖要等整棵正文重新挂载后再恢复。
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _selectionResumeScheduled = false;
      if (!mounted || !_active) return;
      _selectionSession.attach();
      _scheduleGeometry();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_focused) WidgetsBinding.instance.removeObserver(this);
    _stopWaitingForBackGesture();
    _caretBlink.dispose();
    _caretRepaint.dispose();
    _caretAnimation?.dispose();
    _animatedCaret.dispose();
    _chromeTransition.dispose();
    _selectionSession
      ..removeListener(_handleSelectionSessionChanged)
      ..dispose();
    _selectionBackend.dispose();
    _ime.dispose();
    _unbindInherited();
    _listenedFocusNode.removeListener(_handleFocusChanged);
    _scopeOrNull?.dispose();
    _buffer
      ..removeListener(_handleChanged)
      ..dispose();
    _caretGeometry.dispose();
    _linePitch.dispose();
    _ownFocusNode?.dispose();
    _ownVertical?.dispose();
    _ownHorizontal?.dispose();
    super.dispose();
  }

  // --- 状态同步 ---------------------------------------------------------

  void _handleReplacement(EditableEdit edit) {
    final scope = _scopeOrNull;
    if (scope != null && scope.config.inlineRules.isNotEmpty) {
      final rules = scope.config.inlineRules, revision = _buffer.docRevision, previous = _inlineEdits;
      final ranges = previous != null && previous.revision == revision - 1 && identical(previous.rules, rules)
          ? previous.ranges
          : [
              for (final row in scope.lines.values)
                if (row.laidOut)
                  for (final range in row.lineLayout.inlineProjection?.ranges ?? const <TextRange>[])
                    TextRange(start: row.lineLayout.start + range.start, end: row.lineLayout.start + range.end),
            ];
      final start = edit.start, end = edit.start + edit.removed.length;
      final delta = edit.inserted.length - edit.removed.length;
      // 回收行在通知后会失效。下一帧前只沿用未被改动的真实组件，不能重新猜测规则是否会返回 Widget。
      _inlineEdits = (
        revision: revision,
        rules: rules,
        ranges: [
          for (final range in ranges)
            if (range.end <= start)
              range
            else if (range.start >= end)
              TextRange(start: range.start + delta, end: range.end + delta),
        ],
      );
    }
    didReplaceText(edit);
  }

  void _handleChanged() {
    final buffer = _buffer;
    final textChanged = buffer.docRevision != _revision;
    final selection = buffer.selection;
    final previousSelection = _lastSelection;
    final selectionChanged = selection != previousSelection;
    _revision = buffer.docRevision;
    _lastSelection = selection;
    if (textChanged || buffer.hasActiveImeComposition || (selectionChanged && selection != _caretMotion?.selection)) {
      _stopCaretMotion();
    }
    if (!_keepXGoal) _xGoal = null;
    // 文字一变，句柄和工具条指向的范围就过期了。
    if (textChanged) {
      // 行数不变时，正文行与占位文字由渲染对象增量更新，语义节点单独刷新。
      if (_linesKey?.$2 != buffer.lineCount) {
        if (mounted) setState(() {});
      } else {
        _updateEditorSemantics();
      }
      _selectionSession.contentChanged();
      _selectionSession.contextMenuOpen = false;
    }
    _restartBlink();
    _ime.sync();
    if (_focused && !_selectionSession.isSelectionDragActive && (textChanged || selectionChanged)) _scheduleReveal();
    _scheduleGeometry();
    // 调整方向或亲和性没有产生新范围，失焦也不会主动移交原选区。
    if (selection.start != previousSelection?.start || selection.end != previousSelection?.end) {
      _syncSelectionOwnership();
    }
    didChangeEditing();
  }

  void _syncSelectionOwnership({bool onlyIfVisible = false}) {
    final generation = ++_selectionOwnershipGeneration;
    final selection = _buffer.selection;
    if (!_selectionBackend.enabled || _routePopped || !selection.isValid || selection.isCollapsed) {
      _selectionSession.syncSelectionOwnership(hasRange: false);
      return;
    }
    final scheduler = SchedulerBinding.instance;
    final phase = scheduler.schedulerPhase;
    if (!onlyIfVisible && _active && (phase == SchedulerPhase.idle || phase == SchedulerPhase.postFrameCallbacks)) {
      _selectionSession.syncSelectionOwnership(hasRange: true);
      return;
    }
    // 初挂预选和构建期写入不能同步清除其他控件的范围；仅发布本次绑定仍有效的变更。
    scheduler.addPostFrameCallback((_) {
      if (mounted &&
          _active &&
          !_routePopped &&
          generation == _selectionOwnershipGeneration &&
          _selectionBackend.enabled &&
          // 未持焦且隐藏的预选只是存量范围，不算新活跃选区。
          (!onlyIfVisible || _focusNode.hasFocus || retainSelectionOnBlur)) {
        _selectionSession.syncSelectionOwnership(hasRange: true);
      }
    });
    scheduler.ensureVisualUpdate();
  }

  void _handleFocusChanged() {
    final focused = _focusNode.hasFocus && !_usesDocumentSelection;
    if (focused == _focused) {
      // 只读状态不进入编辑，但实际焦点变化仍须提交给辅助技术。
      _updateEditorSemantics();
      return;
    }
    if (focused) {
      _stopWaitingForBackGesture();
    } else if (_route?.isCurrent == true && !_routePopped) {
      final gesture = _route?.navigator?.userGestureInProgressNotifier;
      if (gesture?.value == true) {
        // 预测返回会临时禁用路由焦点，等取消或确认后再处理选区外观。
        _backGesture = gesture!..addListener(_handleBackGestureChanged);
      }
    }
    setState(() => _focused = focused);
    if (!focused) _stopCaretMotion();
    if (focused) _appResumed = _isResumed(WidgetsBinding.instance.lifecycleState);
    _updateEditorSemantics();
    _syncSelectionVisible();
    _restartBlink();
    if (focused) {
      _lastBottomViewInset = View.of(context).viewInsets.bottom;
      WidgetsBinding.instance.addObserver(this);
      _prepareInputConnection();
      _scheduleReveal();
      // 获焦后预选才可能显示，等本次点击可能引起的光标折叠完成后再认领。
      if (!_buffer.selection.isCollapsed) _syncSelectionOwnership(onlyIfVisible: true);
    } else {
      WidgetsBinding.instance.removeObserver(this);
      if (_selectionSession.contextMenuOpen) {
        _selectionSession.cancelGesture();
      } else {
        _selectionSession.cancel();
      }
      if (_backGesture == null) _selectionSession.hideChrome();
      finishEditingOnBlur();
      _ime.close();
    }
    _scheduleGeometry();
    didChangeFocus(focused);
  }

  void _stopWaitingForBackGesture() {
    _backGesture?.removeListener(_handleBackGestureChanged);
    _backGesture = null;
  }

  void _handleBackGestureChanged() {
    final gesture = _backGesture;
    if (gesture == null || gesture.value) return;
    final node = _focusNode;
    // Flutter 在下一次布局前才重新允许路由及子节点取焦。
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_backGesture, gesture) || gesture.value) return;
      if (_route?.isCurrent == true && !_routePopped && identical(node, _focusNode) && node.canRequestFocus) {
        node.requestFocus();
      } else {
        _stopWaitingForBackGesture();
        _syncSelectionVisible();
        _selectionSession.hideChrome();
      }
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _handleRoutePop(bool didPop, Object? _) {
    if (!didPop) return;
    _routePopped = true;
    _stopWaitingForBackGesture();
    _syncSelectionVisible();
    _selectionSession
      ..cancel()
      ..hideChrome()
      ..contextMenuOpen = false;
  }

  /// 附属动作请求编辑器已有的焦点，不改动选区。
  @protected
  void requestEditorFocus() {
    if (!_focusNode.hasFocus && _focusNode.canRequestFocus) _focusNode.requestFocus();
  }

  void _requestKeyboard({bool requireCaret = false}) {
    final focus = _focusNode;
    requestEditorFocus();
    // 点击须确认落下光标。自动聚焦也允许带着预选文本进入编辑。
    if (requireCaret && !_buffer.selection.isCollapsed) return;
    if (_focused && focus.hasFocus) {
      _ime.show();
      return;
    }
    if (_showInputOnFocus) return;
    // 焦点在微任务中提交。组件卸载或焦点转移后，丢弃这次显示请求。
    scheduleMicrotask(() {
      if (mounted &&
          _focused &&
          focus.hasFocus &&
          identical(focus, _focusNode) &&
          (!requireCaret || _buffer.selection.isCollapsed)) {
        _ime.show();
      }
    });
  }

  void _prepareInputConnection() {
    // 移动端持焦只建立连接，自动聚焦和确认点击各自发起软键盘请求。
    if (_showInputOnFocus) {
      _ime.show();
    } else {
      _ime.attach();
    }
  }

  @override
  void didChangeMetrics() {
    if (!mounted || !_focused) return;
    // Scaffold 可能已消费 MediaQuery 的底部 inset；直接读窗口，等视口重新布局后再滚动。
    final bottom = View.of(context).viewInsets.bottom;
    if (bottom == _lastBottomViewInset) return;
    final openedFurther = bottom > _lastBottomViewInset;
    _lastBottomViewInset = bottom;
    if (openedFurther) _scheduleReveal();
    _scheduleGeometry();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 只在持焦期间注册观察者；失焦时光标本就不计时。
    final resumed = _isResumed(state);
    if (resumed == _appResumed) return;
    _appResumed = resumed;
    _syncCaretVisibility();
  }

  static bool _isResumed(AppLifecycleState? state) => state == null || state == AppLifecycleState.resumed;

  // 任何输入、移动光标或按下指针后光标先保持常亮 resumeDelay，再按亮灭时长闪烁。
  void _restartBlink() {
    _caretBlink.restart(run: _blinkShouldRun);
    _caretRepaint.notify();
  }

  // 拖光标水滴与鼠标拖选时光标常亮；浮层被关闭后计时照常推进，自动恢复闪烁。
  bool get _caretHeld =>
      (_selectionSession.isHandleDragInProgress && _buffer.selection.isCollapsed) || _desktopMouseSelecting;

  bool get _desktopMouseSelecting =>
      _desktopPointerBehavior &&
      _selectionSession.isPointerDragging &&
      _selectionSession.activePointerKind == PointerDeviceKind.mouse;

  bool get _desktopPointerBehavior => _selectionSession.policy.placeCaretOutsideRangeOnMouseDown;

  // 手势结束后保留活动端，触摸选区继续使用原有的句柄与工具条。
  bool get _desktopRangeCaret =>
      _desktopMouseSelecting ||
      (_desktopPointerBehavior && !_selectionSession.mobileChrome && _selectionSession.activePointerKind == null);

  /// 静止的光标此刻是否可以绘制：已持焦且可编辑、样式可见且不透明、没有选区或允许在选区中显示。
  ///
  /// 触摸选区（句柄与工具条）不经过 [_desktopRangeCaret]，因此一律不显示。
  bool get _caretPaintable {
    final caret = _caret;
    if (caret == null || readOnly || !_focused || !caret.visible || caret.color.a <= 0) return false;
    return _buffer.selection.isCollapsed || (caret.showInSelection && _desktopRangeCaret);
  }

  /// 是否需要闪烁计时：光标可绘制、没有跳动动画、闪烁开启，且 ticker 与应用都处于活动状态。
  bool get _blinkShouldRun =>
      _caretPaintable && _caretMotion == null && _caret!.blink.enabled && _tickerEnabled && _appResumed;

  // 条件变化时按需开始或停止计时，已在计时则保持相位；同时请叠层重绘。
  void _syncCaretVisibility() {
    if (_disposed) return;
    _caretBlink.update(run: _blinkShouldRun);
    _caretRepaint.notify();
  }

  void _configureBlink(_ResolvedCaret caret) {
    if (!_caretBlink.configure(caret.blink)) return;
    if (_caretBlink.active) _restartBlink();
  }

  /// 换上新解析的光标样式；值相等时什么都不做，不重绘、不重新计时。
  void _applyCaret(_ResolvedCaret caret) {
    if (caret == _caret) return;
    _caret = caret;
    _configureBlink(caret);
    _syncCaretVisibility();
  }

  ElTransition? _editorTransition(ElTransitionField field) {
    final source = _styleSource;
    return CascadeTick.firstCoveringTransition(
      style: source?.style,
      state: source?.internalStateBits ?? 0,
      field: field,
    );
  }

  _ResolvedCaret _resolveCaret(TextStyle text) => _resolveCaretStyle(
    defaultCaretStyle.merge(caretStyle),
    text.color ?? text.foreground?.color ?? _defaultCaretColor,
    _editorTransition(ElTransitionField.transform),
  );

  /// 叠层绘制光标：静止、闪烁、渐变与跳动都在这里。
  ///
  /// 位置在绘制时按行的变换现算，滚动与重排的当帧即可跟上；越出视口的部分被裁掉。
  /// height、offset、radius 只作用于这里，几何查询仍用逻辑矩形。
  void _paintCaret(Canvas canvas, Size size) {
    final caret = _caret;
    final layout = _editableLayout;
    if (caret == null || layout == null) return;
    final motion = _caretMotion;
    Rect? logical;
    if (motion != null) {
      logical = _animatedCaret.value ?? motion.from;
    } else if (_caretPaintable) {
      final selection = _buffer.selection;
      final hit = _caretIn(selection.extentOffset, selection.affinity);
      if (hit != null) logical = _transformCaret(hit, layout).shift(-layout.viewportRect.topLeft);
    }
    if (logical == null || !logical.isFinite) return;
    final opacity = motion != null || _desktopMouseSelecting ? 1.0 : _caretBlink.opacity.value;
    final alpha = caret.color.a * opacity.clamp(0.0, 1.0);
    if (alpha <= 0) return;
    var rect = logical;
    final height = caret.height;
    if (height != null && height < rect.height) {
      rect = Rect.fromLTWH(rect.left, rect.center.dy - height / 2, rect.width, height);
    }
    rect = rect.shift(caret.offset);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(caret.radius)),
        Paint()..color = caret.color.withValues(alpha: alpha),
      )
      ..restore();
  }

  void _scheduleReveal() {
    if (_revealScheduled || _selectionSession.isSelectionDragActive) return;
    _revealScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      // 长按和拖选期间由触点控制视口，保持放大镜与手指对齐。
      if (mounted && _active && _focused && !_selectionSession.isSelectionDragActive) revealCaret();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _scheduleGeometry() {
    if (_geometryScheduled) {
      // 帧尾显露光标仍可能使祖先滚动，不能把下一轮布局后的校准并进当前回调。
      if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.postFrameCallbacks) _geometryAfterLayout = true;
      return;
    }
    _geometryScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _geometryScheduled = false;
      final afterLayout = _geometryAfterLayout;
      _geometryAfterLayout = false;
      if (!mounted || !_active) return;
      final current = _buffer.selection;
      if (_inlineEdits != null) {
        final lines = _scopeOrNull?.lines;
        // 更早的帧尾回调可能刚写入原文，此时仍要给下一次排版前的按键保留区间。
        if (lines?[_buffer.lineAtOffset(current.start)]?.laidOut != false &&
            lines?[_buffer.lineAtOffset(current.end)]?.laidOut != false) {
          _inlineEdits = null;
        }
      }
      // 外部规则数据可以把光标所在的原文变成组件，完成排版后再同步边界。
      final selection = isComposing ? current : _alignInlineSelection(current);
      if (selection != current) _buffer.setSelection(selection);
      final caret = _caretIn(selection.extentOffset, selection.affinity);
      final global = caret == null ? null : _transformCaret(caret, null);
      if (_caretMotion case final motion?) {
        final layout = _editableLayout;
        if (layout == null || _caretInViewport(layout, selection) != motion.to) _stopCaretMotion();
      }
      _geometryDocRevision = _buffer.docRevision;
      _ime.syncGeometry(caret);
      _caretGeometry.value = global;
      _linePitch.publish();
      _selectionBackend.publishGeometry();
      if (afterLayout) _scheduleGeometry();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _handleSelectionSessionChanged() {
    if (!mounted) return;
    _syncSelectionVisible();
    _restartBlink();
    _scheduleGeometry();
  }

  void _handleSelectionHandleExtents(({double start, double end}) value) {
    if (value == _selectionHandleBottoms) return;
    final previous = _selectionHandleBottom;
    _selectionHandleBottoms = value;
    if (_lastBottomViewInset > 0 && _selectionHandleBottom > previous) _scheduleReveal();
  }

  // --- 样式级联 ---------------------------------------------------------

  void _unbindInherited() {
    _styleSource?.ensureCascadeBridgeChanges().removeListener(_handleInheritedChanged);
    _styleSource = null;
  }

  /// 段落方向与对齐不属于 TextStyle，需要单独跟随已提交的段落样式。
  ///
  /// [context] 位于编辑器根 ElView 之内，样式源就是编辑器自己的视图，`style.style` 与祖先级联都由它合并。
  void _bindInherited(BuildContext context) {
    final source = StyleDependencyScope.maybeHostOf(context);
    if (identical(source, _styleSource)) return;
    _unbindInherited();
    _styleSource = source;
    source?.ensureCascadeBridgeChanges().addListener(_handleInheritedChanged);
  }

  void _handleInheritedChanged() {
    // 样式源是编辑器自己的根 ElView，卸载与换父途中仍会通知；失活期间不读祖先，重新激活后的构建会重新解析。
    if (!mounted || !_active) return;
    final scope = _scopeOrNull;
    if (scope == null) return;
    // 根 ElView 与内层 Builder 之间没有 Directionality / MediaQuery，State 自身的 context 读到的环境相同。
    scope.update(config: _resolveConfig(context, scope.config.style));
    _ime.syncStyle();
  }

  /// 正文样式取自编辑器根 ElView 的级联结果。
  ///
  /// textOptions 只作用于声明它的视图、不向后代继承；`style.style` 没有声明时，
  /// 行高分布与基线沿用外层视图的声明，与正文直接读外层视图时一致。
  TextStyle _bodyTextStyle(BuildContext context) {
    final text = ElView.of(context).textStyle;
    if (viewStyle?.textOptions != null) return text;
    final outer = StyleDependencyScope.maybeHostOf(this.context)?.style?.textOptions;
    if (outer == null || (outer.leadingDistribution == null && outer.textBaseline == null)) return text;
    return text.copyWith(
      leadingDistribution: outer.leadingDistribution ?? text.leadingDistribution,
      textBaseline: outer.textBaseline ?? text.textBaseline,
    );
  }

  EditableTextConfig _resolveConfig(BuildContext context, TextStyle text) {
    final inherited = _styleSource?.committedResolvedStyle;
    final radius = selectionRadius;
    assert(radius.isFinite && radius >= 0, 'selectionRadius 必须是非负有限值');
    final caret = _resolveCaret(text);
    _applyCaret(caret);
    _chromeTransition.value = _editorTransition(ElTransitionField.opacity);
    return EditableTextConfig(
      style: text,
      direction: inherited?.inheritedBox.direction ?? Directionality.maybeOf(context) ?? TextDirection.ltr,
      align: inherited?.inheritedText.textAlign ?? TextAlign.start,
      scaler: MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
      softWrap: softWrap,

      // 不可见的光标仍按宽度留位，颜色继续作为句柄的缺省色。
      caretColor: caret.color,
      caretWidth: caret.width,
      selectionColor: _selectionColors.background,
      selectionTextColor: _selectionColors.foreground,
      selectionExtendToLineEnd: selectionExtendToLineEnd,
      selectionRadius: radius,
      composingUnderline: composingUnderline,
      obscuringCharacter: obscuringCharacter,
      trailing: switch (trailingText) {
        final suffix? when suffix.isNotEmpty && _buffer.singleLine => (
          text: suffix,
          showWhenEmpty: placeholder?.isNotEmpty != true,
        ),
        _ => null,
      },
      spanBuilder: spanBuilder,
      inlineRules: _obscured ? const {} : inlineRules,
    );
  }

  // --- 几何查询 ---------------------------------------------------------

  RenderBox? get _box {
    if (!_active) return null;
    final render = context.findRenderObject();
    return render is RenderBox && render.hasSize ? render : null;
  }

  _RenderEditableLayout? get _editableLayout {
    if (!_active) return null;
    final render = _layoutKey.currentContext?.findRenderObject();
    return render is _RenderEditableLayout && render.attached && render.hasSize ? render : null;
  }

  Rect? get _textViewportGlobal {
    final layout = _editableLayout;
    return layout == null ? null : MatrixUtils.transformRect(layout.getTransformTo(null), layout.viewportRect);
  }

  List<RenderEditableLine> get _mountedLines => [
    for (final line in _scope.lines.values)
      if (line.hasViewportOffset) line,
  ]..sort((a, b) => a.index.compareTo(b.index));

  ({RenderEditableLine render, Rect rect})? _caretIn(int offset, TextAffinity affinity, {double? width}) {
    final clamped = offset.clamp(0, _buffer.length);
    final render = _scopeOrNull?.lines[_buffer.lineAtOffset(clamped)];
    if (render == null || !render.hasViewportOffset) return null;
    final layout = render.lineLayout;
    return (
      render: render,
      rect: layout.caretRect(clamped - layout.start, affinity, width ?? _scope.config.caretWidth),
    );
  }

  Rect _transformCaret(({RenderEditableLine render, Rect rect}) caret, RenderObject? target) =>
      MatrixUtils.transformRect(caret.render.getTransformTo(target), caret.rect);

  // --- 平台动作 ---------------------------------------------------------

  TextInputAction get _inputAction =>
      (inputConfiguration ?? defaultInputConfiguration)?.inputAction ??
      (_buffer.singleLine ? TextInputAction.done : TextInputAction.newline);

  void _performAction(TextInputAction action) {
    // 多行文本的换行已经由输入法作为文字插入。
    if (action == TextInputAction.newline && !_buffer.singleLine) return;
    _buffer.finishImeComposition();
    onAction(action);
    if (!mounted) return;
    didPerformAction(action);
    if (!mounted) return;
    switch (action) {
      case TextInputAction.done || TextInputAction.go || TextInputAction.search || TextInputAction.send:
        _focusNode.unfocus();
      case TextInputAction.next:
        _focusNode.nextFocus();
      case TextInputAction.previous:
        _focusNode.previousFocus();
      default:
        break;
    }
  }

  /// 只读时按下即持焦，选择交给文档选区。
  ElEvent get _readOnlyEvents => ElEvent(onTapDown: (_) => _focusNode.requestFocus());

  void _replaceSelection(String text) {
    final selection = _alignInlineSelection(_buffer.selection);
    _buffer.applyInput(selection.start, selection.end, text);
  }

  // --- 构建 -------------------------------------------------------------

  String? get _semanticValue {
    if (_obscured) return obscuringCharacter! * _buffer.length;
    final limit = semanticValueLimit;
    return limit == null || _buffer.length <= limit ? _buffer.text : null;
  }

  ElSemantics _editorSemantics(String? value) {
    final editable = !disabled && !readOnly;
    final selectable = !disabled && _interactive;
    return ElSemantics(
      properties: SemanticsProperties(
        textField: true,
        enabled: !disabled,
        focused: _semanticFocused,
        multiline: !_buffer.singleLine,
        readOnly: disabled || readOnly,
        obscured: _obscured,

        value: value,
        maxValueLength: _buffer.maxLength,
        currentValueLength: _buffer.length,
        onTap: disabled ? null : (readOnly ? requestEditorFocus : () => _requestKeyboard(requireCaret: true)),
        onSetText: editable ? _semanticSetText : null,
        onSetSelection: selectable ? _semanticSetSelection : null,
        onMoveCursorForwardByCharacter: selectable ? _semanticForwardCharacter : null,
        onMoveCursorBackwardByCharacter: selectable ? _semanticBackwardCharacter : null,
        onMoveCursorForwardByWord: selectable ? _semanticForwardWord : null,
        onMoveCursorBackwardByWord: selectable ? _semanticBackwardWord : null,
      ),
    );
  }

  void _updateEditorSemantics() {
    if (!_active) return;
    if (_editorKey.currentContext?.findRenderObject() case final ElRenderView box when box.attached) {
      final previous = box.semantics?.properties;
      final value = _semanticValue;
      if (previous?.value != value ||
          previous?.focused != _semanticFocused ||
          previous?.maxValueLength != _buffer.maxLength ||
          previous?.currentValueLength != _buffer.length) {
        box.semantics = _editorSemantics(value);
      }
    }
  }

  Widget? _lines;
  (EditableScope, int, bool)? _linesKey;

  // 行列表按共享状态、行数和是否启用行内组件复用，回收列表不必逐个刷新已挂载的行。
  Widget _linesSliver(EditableScope scope) {
    final key = (scope, _buffer.lineCount, scope.config.inlineRules.isNotEmpty);
    if (_lines case final lines? when _linesKey == key) return lines;
    _linesKey = key;
    return _lines = ElSliverList.recycler(
      controller: _rows,
      itemCount: _buffer.lineCount,
      itemBuilder: (context, row) => ValueListenableBuilder<int>(
        valueListenable: row,
        builder: (context, index, _) =>
            key.$3 ? EditableInlineLine(scope: scope, index: index) : EditableLine(scope: scope, index: index),
      ),
    );
  }

  // 外层选择宿主本次构建所用的句柄色。光标色要到根 ElView 之内才解析得出，两者不一致时补一帧。
  Color? _hostHandleColor;
  bool _handleColorSyncScheduled = false;

  /// 外层构建时对光标色的最佳估计：已解析过就用上一次的结果，首帧按声明与外层视图的文字色推断。
  Color _estimatedCaretColor(BuildContext context) {
    if (_scopeOrNull case final scope?) return scope.config.caretColor;
    return viewStyle?.color ??
        StyleDependencyScope.maybeHostOf(context)?.committedResolvedStyle.inheritedText.color ??
        _defaultCaretColor;
  }

  void _syncHandleColor(Color resolved) {
    if (resolved == _hostHandleColor || _handleColorSyncScheduled) return;
    _handleColorSyncScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _handleColorSyncScheduled = false;
      if (!mounted || _disposed) return;
      final scope = _scopeOrNull;
      if (scope == null || (selectionHandleColor ?? scope.config.caretColor) == _hostHandleColor) return;
      setState(() {});
    });
  }

  /// 根 ElView 之内的正文：文字样式、选区颜色与样式依赖都从编辑器自己的视图读取。
  @protected
  Widget buildEditable(BuildContext context) {
    // 这里只构建正文滚动；多行滚动条固定装配在编辑根外层。
    _bindInherited(context);
    final text = _bodyTextStyle(context);
    _selectionColors = resolveSelectionColors(context);
    final config = _resolveConfig(context, text);
    final scope = _scopeOrNull ??= EditableScope(_buffer, config);
    final textStyleChanged = scope.config.style != text;
    scope.update(config: config, selectionVisible: _selectionShown);
    if (textStyleChanged) _ime.syncStyle();
    _syncHandleColor(selectionHandleColor ?? config.caretColor);

    final lineSliver = _linesSliver(scope);
    final lines = _EditableContentPadding(scope: scope, sliver: lineSliver);
    Widget decorateViewport(BuildContext context, Widget viewport) => _EditableLayout(
      key: _layoutKey,
      scope: scope,
      minLine: widget.minLine,
      maxLine: widget.maxLine,
      singleLine: _buffer.singleLine,
      paddingHost: _styleSource,
      paddingResolver: resolveContentPadding,
      horizontalScroll: softWrap ? null : _horizontal,
      onLayout: _scheduleGeometry,
      onLinesChanged: config.inlineRules.isEmpty
          ? _caretRepaint.notify
          : () {
              _caretRepaint.notify();
              _scheduleGeometry();
            },
      // 只读正文由下面的文档根决定是否参与；可编辑的密码框与禁用交互的正文不进入外层文档。
      documentMember: readOnly || (_interactive && !_obscured),
      documentAtomic: documentAtomic,
      viewport: viewport,
      caretMotion: RepaintBoundary(
        child: CustomPaint(
          key: _caretLayerKey,
          painter: _EditableCaretPainter(
            this,
            Listenable.merge([
              _caretBlink.opacity,
              _caretRepaint,
              _animatedCaret,
              _vertical,
              // 换行时没有横向滚动，不为监听而创建控制器。
              if (!softWrap) _horizontal,
            ]),
          ),
        ),
      ),
      placeholder: switch (placeholder) {
        final text? => EditablePlaceholder(
          scope: scope,
          text: text,
          singleLine: _buffer.singleLine,
          style: placeholderStyle,
        ),
        null => null,
      },
    );
    final cache = ScrollCacheExtent.pixels(cacheExtent);
    final Widget scroll = softWrap
        ? ElScroll.sliver(
            controller: _vertical,
            physics: scrollPhysics,
            scrollCacheExtent: cache,
            shrinkWrap: config.inlineRules.isNotEmpty,
            viewportDecorator: decorateViewport,
            slivers: [lines],
          )
        : TwoAxisScroll.sliver(
            horizontalController: _horizontal,
            verticalController: _vertical,
            // 最长行宽在行排版后写入，横向内容宽度在外层布局时读取最新值。
            contentWidth: (_) => scope.contentWidth.value + scope.contentPadding.value.horizontal,
            widthListenable: scope.contentWidth,
            physics: scrollPhysics,
            scrollCacheExtent: cache,
            scrollbars: false,
            viewportDecorator: decorateViewport,
            slivers: [lines],
          );
    // 笔与鼠标一样在正文上拖选文字，不拖动滚动；触摸仍按平台拖动滚动。
    final behavior = ScrollConfiguration.of(context);
    return ScrollConfiguration(
      behavior: behavior.copyWith(
        scrollbars: false,
        dragDevices: behavior.dragDevices.difference(const {
          PointerDeviceKind.stylus,
          PointerDeviceKind.invertedStylus,
        }),
      ),
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification is ScrollUpdateNotification) _stopCaretMotion();
          _scheduleGeometry();
          return false;
        },
        child: _EditableBodySemantics(state: this, child: scroll),
      ),
    );
  }

  /// 在编辑根内组合正文与附属控件。默认直接使用正文。
  @protected
  Widget buildContent(BuildContext context, Widget editable) =>
      widget.contentBuilder?.call(context, editable) ?? editable;

  /// 构建承载样式、焦点、事件和语义的编辑根。
  ///
  /// [content] 在根视图下挂载后构建，正文和附属布局由此读取实际的根样式。
  @protected
  ElView buildView(BuildContext context, Widget content) {
    return ElView(
      focusNode: _focusNode,
      // 透明命中面保证正文内的空白同样可以定位光标；调用方的 viewStyle 合并在其上。
      // 输入宿主可把已解析的 padding 交给 editor，保留根的状态与过渡解析。
      style: ElStyle(
        bgColor: const Color(0x00000000),
        cursor: SystemMouseCursors.text,
        direction:
            StyleDependencyScope.maybeHostOf(context)?.committedResolvedStyle.inheritedBox.direction ??
            Directionality.of(context),
      ).merge(viewStyle),
      disabled: disabled,
      event: _events(),
      semantics: _editorSemantics(_semanticValue),
      child: content,
    );
  }

  @override
  Widget build(BuildContext context) {
    _blocked = SelectionTextBoundary.blocks(context);
    final policy = _selectionPolicy(context);
    _selectionSession.policy = policy;
    if (!_interactive && _selectionSession.mobileChrome) _selectionSession.hideChrome();
    _ime.updateAutofillGroup(AutofillGroup.maybeOf(context));
    // 掩码等钩子可能经子类 setState 改变（例如密码明文切换），不经过 didUpdateWidget；配置确有变化才下发。
    _ime.updateConfiguration();
    final handleColor = _hostHandleColor =
        selectionHandleColor ?? defaultCaretStyle.merge(caretStyle).color ?? _estimatedCaretColor(context);
    final content = Builder(builder: (context) => buildContent(context, buildEditable(context)));
    // 固定正文身份，模式切换时继续沿用已有行与滚动宿主。
    Widget editorRoot = KeyedSubtree(key: _editorKey, child: buildView(context, content));
    if (_keepFocusGroup case final group?) {
      editorRoot = KeepFocusScope(groupId: group, editor: _focusNode, child: editorRoot);
    }
    return _buildInteractionHost(editorRoot, policy, handleColor);
  }

  Widget _buildInteractionHost(Widget editorRoot, SelectionSessionPolicy policy, Color handleColor) {
    // 多行滚动条固定覆盖整个根视图；正文、附属槽位和 padding 都在它里面。
    // 外层普通指针供默认滚动条继承，正文命中时仍由内部文本光标接管。
    if (!_buffer.singleLine && scrollbars) {
      final behavior = ScrollConfiguration.of(context);
      final vertical = behavior.buildScrollbar(context, editorRoot, ScrollableDetails.vertical(controller: _vertical));
      Widget bars = identical(vertical, editorRoot)
          ? editorRoot
          : KeyedSubtree(key: _verticalScrollbarKey, child: vertical);
      if (!softWrap) {
        final horizontal = behavior.buildScrollbar(
          context,
          bars,
          ScrollableDetails.horizontal(controller: _horizontal),
        );
        if (!identical(horizontal, bars)) bars = KeyedSubtree(key: _horizontalScrollbarKey, child: horizontal);
      }
      // Painter 命中轨道后才由外层提供普通指针；未命中时正文仍采用文本光标。
      editorRoot = ElView(
        style: const ElStyle(cursor: SystemMouseCursors.basic),
        child: bars,
      );
    }
    // 非 Web 的只读正文并入文档选区；Web 保留原生只读输入节点供浏览器复制。
    final host = _usesDocumentSelection
        ? ElDocsSelection(
            enabled: _interactive,
            showHandles: enabledSelectionHandles && mobileSelectionPlatform,
            showMagnifier: enabledMagnifier,
            showToolbar: enabledSelectionToolbar && mobileSelectionPlatform,
            contextMenuEnabled: enabledContextMenu,
            verticalAutoScrollBeltExtent: verticalAutoScrollBeltExtent,
            horizontalAutoScrollBeltExtent: horizontalAutoScrollBeltExtent,
            child: editorRoot,
          )
        : SelectionHost(
            session: _selectionSession,
            handleColor: handleColor,
            actions: _selectionActions,
            actionsListenable: _buffer,
            transitionListenable: _chromeTransition,
            enabled: !disabled,
            visibility: (
              handles: _interactive && enabledSelectionHandles,
              magnifier: _interactive && enabledMagnifier,
              toolbar: _interactive && enabledSelectionToolbar && !_useNativeContextMenu,
              contextMenu: _interactive && enabledContextMenu && !_useNativeContextMenu,
            ),
            tapRegionGroupId: _tapRegionGroup,
            onContextMenuChanged: (_) => _syncSelectionVisible(),
            onHandleExtentsChanged: _handleSelectionHandleExtents,
            globalToLocal: _selectionBackend.globalToChromeLocal,
            // 正文内起手由编辑器处理，外层起手仍能选到已登记的正文。
            child: SelectionIsland(child: editorRoot),
          );
    // 点到编辑器（及同组区域）以外即失焦，规则见 _handleTapOutside。
    return PopScope<Object?>(
      onPopInvokedWithResult: _handleRoutePop,
      child: TapRegion(
        groupId: _tapRegionGroup,
        onTapOutside: _handleTapOutside,
        onTapUpOutside: _handleTapUpOutside,
        child: host,
      ),
    );
  }
}

/// 光标叠层的重绘信号；行在卸载途中仍可能报告变化，释放后的通知直接忽略。
class _CaretRepaint extends ChangeNotifier {
  bool _disposed = false;

  void notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// [ElEditableViewState.linePitch]：值直接读共享状态，通知推迟到帧尾，避免监听者在布局中重建。
class _LinePitch extends ChangeNotifier implements ValueListenable<double> {
  _LinePitch(this._read);

  final double Function() _read;
  double _published = 0;

  @override
  double get value => _read();

  void publish() {
    final value = _read();
    if (value == _published) return;
    _published = value;
    notifyListeners();
  }
}
