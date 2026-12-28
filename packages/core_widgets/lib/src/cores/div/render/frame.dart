part of 'render.dart';

/// 同一份差异只比较一次。调用方负责继承和通知读者，这里只处理本地视觉变化。
@internal
extension RenderDivBinding on RenderDiv {
  /// 组件与选区按需识别已安装模块，不向应用暴露可变的文字、图标内核。
  DivContent? get content => _content;

  /// 自绘内容的新旧模块只能有一个存活。占位的子树由 Element 在调用前移除。
  void commitContent(Object? payload) {
    _checkAlive();
    final current = _content;
    if (current != null && payload != null && DivContent.canUpdate(current, payload)) {
      current.setPayload(payload);
      return;
    }
    if (current == null && payload == null) return;
    // 新载荷可能含非法占位。校验通过、内容就绪后再释放旧模块。
    final next = DivContent.create(this, payload);
    current?.dispose();
    _content = next;
    if (!managesSlots && attached) next?.attach();
    if (current != null || _committedResolved.box.opacity != null) markNeedsCompositingBitsUpdate();
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  /// 组件路径已经持有字段差异，直接使用它更新这一帧。
  void commitFrame(ResolvedStyle value, FieldMask changed) {
    _checkAlive();
    final previous = _committedResolved;
    if (identical(previous, value)) return;
    _committedResolved = value;
    if (!identical(previous.local, value.local)) _commitLocal(previous, value);
    if (previous.box.opacity != null || value.box.opacity != null) _syncCompositedOpacity(previous, value);
    if (previous.inheritedBox.cursor != value.inheritedBox.cursor ||
        previous.inheritedBox.pointerEvents != value.inheritedBox.pointerEvents) {
      owner?.requestVisualUpdate();
    }
    _content?.styleCommit(previous, value, changed);
    _listenToClipper(attached ? value.box.clipPath : null);
    if (changed.isEmpty) return;

    if (FieldMask.and(changed, layoutAffectingMask).isNotEmpty) markNeedsLayout();
    if (FieldMask.and(changed, paintAffectingMask).isNotEmpty) markNeedsPaint();
    if (FieldMask.has(changed, TransitionField.backdropFilter.index) ||
        FieldMask.has(changed, TransitionField.filter.index)) {
      markNeedsCompositingBitsUpdate();
    }
    if (FieldMask.and(changed, hitBoundsAffectingPaintOnlyMask).isNotEmpty) {
      markNeedsSemanticsUpdate();
      markHitBoundsDirty();
      _publishGeometry();
    }
  }

  /// 由选区等几何消费者按需监听；样式变量和交互不走这里。
  void addGeometryListener(void Function() listener) => (_geometryChanges ??= ValueNotifier(0)).addListener(listener);

  void removeGeometryListener(void Function() listener) => _geometryChanges?.removeListener(listener);

  void _publishGeometry() {
    final changes = _geometryChanges;
    if (changes != null) changes.value++;
  }

  /// 用新子树测量两轴。只读取本轮实际尺寸时不需要额外布局。
  void measureOnLayout(ResolvedStyle? target, void Function(Size current, Size target) complete) {
    _measurement = (target: target, complete: complete);
    markNeedsLayout();
  }

  void cancelMeasurement() => _measurement = null;

  void _listenToClipper(CustomClipper<Path>? next) {
    if (identical(_listenedClipper, next)) return;
    _listenedClipper?.removeListener(_handleClipperReclip);
    _listenedClipper = next;
    _listenedClipper?.addListener(_handleClipperReclip);
  }

  /// 不进入过渡的本地配置也由快照驱动，不能用过渡位图是否为空判断。
  void _commitLocal(ResolvedStyle previous, ResolvedStyle value) {
    if (_pixelSnap != null && value.options?.pixelSnap != true) _setPixelSnap(null);
    if ((previous.options?.pixelSnap == true) != (value.options?.pixelSnap == true) ||
        (previous.options?.snapDecoration == true) != (value.options?.snapDecoration == true) ||
        (previous.options?.isAntiAlias == false) != (value.options?.isAntiAlias == false) ||
        (previous.options?.physicalPixels == true) != (value.options?.physicalPixels == true)) {
      markNeedsPaint();
    }
    if (attached && previous.userSelect != value.userSelect) {
      reattachSelectionParticipantsInSubtree(this);
    }
    if (previous.selectionBackgroundColor != value.selectionBackgroundColor ||
        previous.selectionColor != value.selectionColor) {
      final participant = selectionParticipantOf(this);
      if (participant?.currentSelectionRange != null) participant!.markNeedsPaint();
    }
  }

  /// 仅更新盒装饰的单位换算，不触发样式级联或布局。
  void syncDecorationPixelRatio(double? ratio) {
    _checkAlive();
    final scale = ratio == null ? null : 1 / ratio;
    if (_paintControllerOrNull?._physicalPixel == scale) return;
    _paintController._physicalPixel = scale;
    markNeedsPaint();
  }

  /// 内容实际需要混入前景的 alpha。合成层处理时保持原色，不改写继承样式。
  int contentAlpha(ResolvedStyle style) => _resolveOpacity(style).content;

  /// 提交已匹配内容结构的语义，包括输入框的即时值与选区。
  void commitSemantics(Semantics? value) {
    if (_semantics == value) return;
    _semantics = value;
    markNeedsSemanticsUpdate();
  }

  /// 把本节点的 padding 交给后代 [consumer] 施加，例如编辑器把它作为滚动视口内的内容内边距。
  ///
  /// 移交后本节点的布局与 intrinsic 不再按 padding 内缩，子内容铺满视觉盒；背景、边框与 margin 不变。
  /// [consumer] 通过 [resolvedPadding] 读取已解析的值（含主题、状态变体与过渡），padding 变化时
  /// 本节点在自己的布局中标记后代重新布局。同一时刻只能移交给一个后代，传 null 收回。
  void delegatePadding(RenderObject? consumer) {
    if (identical(_paddingConsumer, consumer)) return;
    _paddingConsumer = consumer;
    _consumedPadding = null;
    markNeedsLayout();
  }

  /// [consumer] 不再施加本节点的 padding 时调用；已移交给其他后代时不受影响。
  void releasePadding(RenderObject consumer) {
    if (identical(_paddingConsumer, consumer)) delegatePadding(null);
  }
}
