/// benchmark 观测探针。
///
/// 用于 benchmark 场景下统计核心热路径的调用次数（cascade tick / builder.build /
/// performLayout / inheritance propagate）。
/// **所有 increment 只在 assert 内跑**，Release 构建下常量表达式全部被裁掉，
/// 零成本。
///
/// 用法（typical）：
///
/// ```dart
/// BenchmarkProbe.reset();
/// await tester.pumpWidget(...);
/// final snapshot = BenchmarkProbe.snapshot();
/// ```
///
/// 不从公共入口导出，也不从这里导入被测的引擎、焦点或渲染模块。
class BenchmarkProbe {
  BenchmarkProbe._();

  /// 按节点记录一次提交内的目标求值、提交与变量派发。仅断言模式调用，不持有节点。
  static void Function(Object node, String stage, Object themeMask)? onCascade;

  static bool trace(Object node, String stage, Object themeMask) {
    onCascade?.call(node, stage, themeMask);
    return true;
  }

  /// 求目标的次数。直接提交已解析的样式和采样动画都不计入。
  static int cascadeTickCount = 0;

  /// [ResolvedStyleBuilder.build] 入口计数。
  static int builderBuildCount = 0;

  /// 真正为后续覆盖保留稀疏字段表的次数；直接读取声明不计入。
  static int declarationListCount = 0;

  /// 局部盒需要可变合并缓冲区的次数，不含直接投影的不可变盒。
  static int boxBufferCount = 0;

  /// [RenderDiv.performLayout] 入口计数。
  static int performLayoutCount = 0;

  /// 从一次提交开始的独立继承遍历次数。
  static int propagateCount = 0;

  /// 收到父表通知的已挂载 Div 数，不含提交起点。
  static int varHostVisits = 0;

  /// 变量表实际触发下游传播的宿主数，包含提交起点。
  static int varHostChanges = 0;

  /// 为变量变化发起的后代遍历次数，包含空遍历。
  static int varChildWalks = 0;

  /// 首次读取变量时创建的依赖源数，不包含文本与选区。
  static int varSources = 0;

  /// 共享依赖源升级为多读者索引的次数，含文本与选区共用的登记机制。
  static int buildDependencyIndexes = 0;

  /// 进入逐键表比较的次数，不等价于遍历的键总数。
  static int varTableChecks = 0;

  /// 合并时复制的基表条目数，不包含局部写入或订阅。
  static int varBaseCopies = 0;

  /// 状态订阅对象的实际分配次数。
  static int stateSourceInstantiateCount = 0;

  /// 样式动画驱动器的实际分配次数。
  static int animDriverInstantiateCount = 0;

  /// 文本排版协作体的实际分配次数。
  static int textLayerInstantiateCount = 0;

  /// 文字选区适配器的实际创建次数。无选区的普通文字首挂不应触发。
  static int textSelectionAdapterCount = 0;

  /// 纯字符串为原始片段树分配的包装次数，不计实际排版使用的最终片段。
  static int plainSourceSpanCount = 0;

  /// 手工固有尺寸缓存的分配次数；现由 RenderBox 管理，保留旧基准字段且恒为零。
  static int intrinsicsCacheInstantiateCount = 0;

  /// 每节点 `PaintController` 实例化累计。
  ///
  /// 无装饰与纯色矩形直接绘制；
  /// 无盒装饰的裸行稳态该值应恒为 0。
  static int paintControllerInstantiateCount = 0;

  /// 扫描完整装饰字段组的次数。首挂无装饰与纯色盒无需逐节点分类。
  static int paintClassifyCount = 0;

  /// 视图焦点对象的实际分配次数；没有焦点来源的节点不分配。
  static int focusStateInstantiateCount = 0;

  /// 焦点环全局高亮模式监听的登记次数。
  static int focusHighlightListenerAddCount = 0;

  /// 焦点环全局高亮模式监听的注销次数。
  static int focusHighlightListenerRemoveCount = 0;

  /// 亮环或迁桶时查询 Flutter View 的次数。
  static int focusViewIdResolveCount = 0;

  /// 事件分发器的实际分配次数。
  static int eventDispatcherInstantiateCount = 0;

  /// 事件按压反馈状态的实际分配次数。
  static int eventPressStateInstantiateCount = 0;

  /// 事件连击与延后点击状态的实际分配次数。
  static int eventTapSequenceInstantiateCount = 0;

  /// 事件键盘会话状态的实际分配次数。
  static int eventKeyboardStateInstantiateCount = 0;

  /// 事件缩放与旋转会话状态的实际分配次数。
  static int eventScaleStateInstantiateCount = 0;

  /// 指针路线速度采样缓冲的实际分配次数。
  static int eventVelocityBufferInstantiateCount = 0;

  /// 指针路线上点击、拖拽、缩放参与对象的实际分配次数；路线上有宿主声明对应能力才创建。
  static int eventRouteTapsInstantiateCount = 0;
  static int eventRouteDragsInstantiateCount = 0;
  static int eventRouteScalesInstantiateCount = 0;

  /// 子树事件结清实际访问的渲染节点数；没有活动输入时为零。
  static int eventTerminateVisitCount = 0;

  /// 每笔 Move 的拖动候选查询、顺序扫描和位移结算访问量；只在断言内累计。
  static int eventDragVisitCount = 0;

  /// 选中换色 overlay 的 `TextPainter.layout` 次数（= 真 shape 次数）。
  ///
  /// 非全选分支要逐 rect clip 重绘，但 overlay 与 rect 无关 —— 一帧应恒 ≤1。
  /// 曾经在 rect 循环里逐次新建 + layout，10 行选区 = 每帧 10 次完整 shape。
  static int selectionOverlayLayoutCount = 0;

  /// 主 TextPainter 的实际配置次数，不包含独立 dry 或选区覆盖层 painter。
  static int textPainterConfigureCount = 0;

  /// 本包 TextPainter 实际收到的排版失效次数，不等于 layout 调用或段落创建次数。
  static int textPainterInvalidationCount = 0;

  /// 组装排版输入的次数。布局后状态不变的首绘应复用刚用过的输入。
  static int textInputCount = 0;

  /// `DivElement._forgottenChildren` 集合分配累计。
  ///
  /// 仅富文本多子路径需要；单 child / 纯文本 / 裸行稳态该值应恒为 0。
  static int forgottenChildrenAllocCount = 0;

  /// 统一虚线边框几何（dash Path）的实际构建次数；纯颜色过渡预热后应不再增长。
  static int dashGeometryBuildCount = 0;

  /// 统一虚线边框几何命中缓存、直接复用的次数。
  static int dashGeometryCacheHitCount = 0;

  /// 重置全部计数字段。
  static void reset() {
    onCascade = null;
    cascadeTickCount = 0;
    builderBuildCount = 0;
    declarationListCount = 0;
    boxBufferCount = 0;
    performLayoutCount = 0;
    propagateCount = 0;
    varHostVisits = 0;
    varHostChanges = 0;
    varChildWalks = 0;
    varSources = 0;
    buildDependencyIndexes = 0;
    varTableChecks = 0;
    varBaseCopies = 0;
    stateSourceInstantiateCount = 0;
    animDriverInstantiateCount = 0;
    textLayerInstantiateCount = 0;
    textSelectionAdapterCount = 0;
    plainSourceSpanCount = 0;
    intrinsicsCacheInstantiateCount = 0;
    paintControllerInstantiateCount = 0;
    paintClassifyCount = 0;
    focusStateInstantiateCount = 0;
    focusHighlightListenerAddCount = 0;
    focusHighlightListenerRemoveCount = 0;
    focusViewIdResolveCount = 0;
    eventDispatcherInstantiateCount = 0;
    eventPressStateInstantiateCount = 0;
    eventTapSequenceInstantiateCount = 0;
    eventKeyboardStateInstantiateCount = 0;
    eventScaleStateInstantiateCount = 0;
    eventVelocityBufferInstantiateCount = 0;
    eventRouteTapsInstantiateCount = 0;
    eventRouteDragsInstantiateCount = 0;
    eventRouteScalesInstantiateCount = 0;
    eventTerminateVisitCount = 0;
    eventDragVisitCount = 0;
    selectionOverlayLayoutCount = 0;
    textPainterConfigureCount = 0;
    textPainterInvalidationCount = 0;
    textInputCount = 0;
    forgottenChildrenAllocCount = 0;
    dashGeometryBuildCount = 0;
    dashGeometryCacheHitCount = 0;
  }

  /// 返回当前所有计数字段的快照。
  static Map<String, int> snapshot() {
    return <String, int>{
      'cascadeTickCount': cascadeTickCount,
      'builderBuildCount': builderBuildCount,
      'boxBufferCount': boxBufferCount,
      'performLayoutCount': performLayoutCount,
      'propagateCount': propagateCount,
      'varHostVisits': varHostVisits,
      'varHostChanges': varHostChanges,
      'varChildWalks': varChildWalks,
      'varSources': varSources,
      'buildDependencyIndexes': buildDependencyIndexes,
      'varTableChecks': varTableChecks,
      'varBaseCopies': varBaseCopies,
      'stateSourceInstantiateCount': stateSourceInstantiateCount,
      'animDriverInstantiateCount': animDriverInstantiateCount,
      'textLayerInstantiateCount': textLayerInstantiateCount,
      'textSelectionAdapterCount': textSelectionAdapterCount,
      'plainSourceSpanCount': plainSourceSpanCount,
      'intrinsicsCacheInstantiateCount': intrinsicsCacheInstantiateCount,
      'paintControllerInstantiateCount': paintControllerInstantiateCount,
      'paintClassifyCount': paintClassifyCount,
      'focusStateInstantiateCount': focusStateInstantiateCount,
      'focusHighlightListenerAddCount': focusHighlightListenerAddCount,
      'focusHighlightListenerRemoveCount': focusHighlightListenerRemoveCount,
      'focusViewIdResolveCount': focusViewIdResolveCount,
      'eventDispatcherInstantiateCount': eventDispatcherInstantiateCount,
      'eventPressStateInstantiateCount': eventPressStateInstantiateCount,
      'eventTapSequenceInstantiateCount': eventTapSequenceInstantiateCount,
      'eventKeyboardStateInstantiateCount': eventKeyboardStateInstantiateCount,
      'eventScaleStateInstantiateCount': eventScaleStateInstantiateCount,
      'eventVelocityBufferInstantiateCount': eventVelocityBufferInstantiateCount,
      'eventRouteTapsInstantiateCount': eventRouteTapsInstantiateCount,
      'eventRouteDragsInstantiateCount': eventRouteDragsInstantiateCount,
      'eventRouteScalesInstantiateCount': eventRouteScalesInstantiateCount,
      'eventTerminateVisitCount': eventTerminateVisitCount,
      'eventDragVisitCount': eventDragVisitCount,
      'selectionOverlayLayoutCount': selectionOverlayLayoutCount,
      'textPainterConfigureCount': textPainterConfigureCount,
      'textPainterInvalidationCount': textPainterInvalidationCount,
      'textInputCount': textInputCount,
      'forgottenChildrenAllocCount': forgottenChildrenAllocCount,
      'dashGeometryBuildCount': dashGeometryBuildCount,
      'dashGeometryCacheHitCount': dashGeometryCacheHitCount,
    };
  }
}
