import 'package:core_widgets/flutter_widgets.dart';

/// 不渲染任何内容的小部件，它的作用仅充当占位符
class EmptyWidget extends LeafRenderObjectWidget {
  const EmptyWidget._();

  static const instance = EmptyWidget._();

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEmpty();
}

class _RenderEmpty extends RenderBox {
  @override
  void performLayout() => size = constraints.smallest;
}

/// 一个功能小部件，让迭代的列表子元素确认自身所在的位置
class ChildIndex extends InheritedWidget {
  const ChildIndex({super.key, required super.child, required this.index, this.start, this.end, this.length});

  /// 当前索引
  final int index;

  /// 迭代元素起始索引，非必需，使用前请确认是否注入
  final int? start;

  /// 迭代元素结束索引，非必需，使用前请确认是否注入
  final int? end;

  /// 迭代元素总长度，非必需，使用前请确认是否注入
  final int? length;

  bool get isStart => index == start;

  bool get isEnd => index == end;

  static ChildIndex? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ChildIndex>();

  static ChildIndex of(BuildContext context) {
    final ChildIndex? result = maybeOf(context);
    assert(result != null, 'No ChildIndex found in context');
    return result!;
  }

  @override
  bool updateShouldNotify(ChildIndex oldWidget) =>
      index != oldWidget.index || start != oldWidget.start || end != oldWidget.end || length != oldWidget.length;
}
