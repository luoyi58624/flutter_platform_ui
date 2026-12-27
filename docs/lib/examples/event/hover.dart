import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// 指针移过色块时，标记相对于色块左上角的位置。
class HoverExample extends StatefulWidget {
  const HoverExample({super.key});

  @override
  State<HoverExample> createState() => _HoverExampleState();
}

class _HoverExampleState extends State<HoverExample> {
  Offset? point;

  @override
  Widget build(BuildContext context) {
    final p = point;
    return Center(
      child: Div(
        event: .new(
          cursor: SystemMouseCursors.precise,
          onPointerEnter: (e) => setState(() => point = e.localPosition),
          onPointerHover: (e) => setState(() => point = e.localPosition),
          onPointerExit: (_) => setState(() => point = null),
          onTap: (e) => setState(() => point = e.localPosition),
        ),
        style: .new(
          width: 272,
          height: 118,
          bgColor: const .new(0xffe5edff),
          color: const .new(0xff2b4779),
          borderRadius: .circular(14),
        ),
        child: SizedBox.expand(
          child: Stack(
            alignment: .center,
            children: [
              Div(
                child: p == null
                    ? '移入鼠标，或点一下'
                    : 'x  ${p.dx.round()}    y  ${p.dy.round()}',
              ),
              if (p != null)
                Positioned(
                  left: p.dx - 5,
                  top: p.dy - 5,
                  child: Div(
                    style: .new(
                      width: 10,
                      height: 10,
                      borderRadius: .circular(5),
                      bgColor: const .new(0xff4764d3),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
