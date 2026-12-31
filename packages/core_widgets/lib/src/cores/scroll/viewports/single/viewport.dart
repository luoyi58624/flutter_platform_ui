part of '../../viewport.dart';

/// 一个普通内容盒的视口。正文直接挂载在视口下，刷新指示器是可选的独立末项。
final class SingleViewport extends _BoxViewport {
  SingleViewport({super.key, required super.config, required Widget child, required super.padding, Widget? refresh})
    : super(children: [child, ?refresh]);

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderSingleViewport(this);
}

final class _RenderSingleViewport(super.view) extends _RenderBodyViewport<SingleViewport> {
  Size _content = .zero;

  @override
  void _onCross() => _onScroll();

  /// 先扣留白，再只保留受限交叉轴的原始松紧约束。干布局不改写正文尺寸和行程。
  @override
  Size _measure(BoxConstraints constraints, {required bool dry}) {
    final body = firstChild!;
    if (body is VirtualSegment) {
      throw FlutterError('Scroll.single 只接受普通盒子，虚拟段请放入 Scroll(children: […])。');
    }
    if (dry && constraints.isTight) return constraints.smallest;
    final budget = _ordinary(constraints);
    if (!dry) body.layout(budget, parentUsesSize: true);
    final content = _padding.inflateSize(dry ? body.getDryLayout(budget) : body.size);
    if (!dry) _content = content;
    return constraints.constrain(content);
  }

  /// 正文不按位置开窗。夹断后的实际偏移直接用于绘制和命中，不必为了夹断再量一次。
  @override
  void _afterLayout(bool gapChanged) => _submit(size, _content);

  @override
  double get _crossContent => _cross(_content);

  @override
  Offset get _origin => _project(firstChild!);
}
