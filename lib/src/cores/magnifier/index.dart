import '../../components/index.dart' show ElComponentProvider, ElMagnifierBuilder;
import '../../official_widgets.dart';
import '../div/index.dart' show ElView, ElStyle;

/// 可直接用于图片预览。采样点由父级声明，或用 GlobalKey 在局部更新。
class ElMagnifier extends StatefulWidget {
  const ElMagnifier({super.key, this.focalPointOffset = Offset.zero, this.opacity = 1, this.builder})
    : assert(opacity >= 0 && opacity <= 1);
  final Offset focalPointOffset;
  final double opacity;
  final ElMagnifierBuilder? builder;

  @override
  ElMagnifierState createState() => ElMagnifierState();
}

class ElMagnifierState extends State<ElMagnifier> {
  Offset? _offset;

  Offset get focalPointOffset => _offset ?? widget.focalPointOffset;

  void sampleAt(Offset offset) {
    if (offset != focalPointOffset) setState(() => _offset = offset);
  }

  @override
  void didUpdateWidget(ElMagnifier oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focalPointOffset != widget.focalPointOffset) _offset = null;
  }

  @override
  Widget build(BuildContext context) {
    final builder = widget.builder ?? ElComponentProvider.of(context).magnifierBuilder;
    if (builder == null) return const ElView();
    final lens = builder(context);
    return ElView(
      style: ElStyle(width: lens.size.width, height: lens.size.height),
      child: Stack(
        alignment: .topLeft,
        fit: .expand,
        children: [lens.build(focalPointOffset: focalPointOffset, opacity: widget.opacity)],
      ),
    );
  }
}
