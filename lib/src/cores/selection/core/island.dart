part of 'core.dart';

/// 编辑器内部的起手边界，不建立注册表或代管外部文档。
class SelectionIsland extends SingleChildRenderObjectWidget {
  /// 包裹自行处理文本手势的编辑区域。
  const SelectionIsland({super.key, this.enabled = true, super.child});

  /// 是否让编辑区域自行处理选择手势。
  final bool enabled;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderSelectionIsland(enabled: enabled);

  @override
  void updateRenderObject(BuildContext context, RenderSelectionIsland renderObject) {
    renderObject.enabled = enabled;
  }
}

/// 只标记当前编辑区域，不查找或订阅外部选区根。
///
/// 启用时区域内的文档根自行处理选择，不并入外层文档。
class RenderSelectionIsland extends RenderProxyBox {
  /// 创建内部编辑边界。
  // 命名参数不能以下划线开头，只能在初始化列表里赋值。
  // ignore: prefer_initializing_formals
  RenderSelectionIsland({bool enabled = true}) : _enabled = enabled;

  /// 是否启用内部手势边界。
  bool get enabled => _enabled;
  bool _enabled;
  set enabled(bool value) {
    if (value == _enabled) return;
    _enabled = value;
    if (attached) visitChildren(_notifyNesting);
  }

  static void _notifyNesting(RenderObject child) {
    if (child is SelectionNestingDependent) {
      (child as SelectionNestingDependent).selectionNestingChanged();
    } else {
      child.visitChildren(_notifyNesting);
    }
  }
}

/// 归属取决于祖先边界的文档根；边界开关变化时重新确定是否并入外层文档。
abstract interface class SelectionNestingDependent {
  /// 祖先边界变化后重新确定归属。
  void selectionNestingChanged();
}
