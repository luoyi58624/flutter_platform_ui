import '../../components/index.dart' show ComponentProvider, MagnifierBuilder;
import '../../official_widgets.dart';
import '../div/index.dart' show Div, Style;

/// 可直接用于图片预览。采样点由父级声明，或用 GlobalKey 在局部更新。
class Magnifier extends StatefulWidget {
  const Magnifier({super.key, this.focalPointOffset = Offset.zero, this.opacity = 1, this.builder})
    : assert(opacity >= 0 && opacity <= 1);
  final Offset focalPointOffset;
  final double opacity;
  final MagnifierBuilder? builder;

  @override
  MagnifierState createState() => MagnifierState();
}

class MagnifierState extends State<Magnifier> {
  Offset? _offset;

  Offset get focalPointOffset => _offset ?? widget.focalPointOffset;

  void sampleAt(Offset offset) {
    if (offset != focalPointOffset) setState(() => _offset = offset);
  }

  @override
  void didUpdateWidget(Magnifier oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focalPointOffset != widget.focalPointOffset) _offset = null;
  }

  @override
  Widget build(BuildContext context) {
    final builder = widget.builder ?? ComponentProvider.of(context).magnifierBuilder;
    if (builder == null) return const Div();
    final lens = builder(context);
    return Div(
      style: Style(width: lens.size.width, height: lens.size.height),
      child: Stack(
        alignment: .topLeft,
        fit: .expand,
        children: [lens.build(focalPointOffset: focalPointOffset, opacity: widget.opacity)],
      ),
    );
  }
}
