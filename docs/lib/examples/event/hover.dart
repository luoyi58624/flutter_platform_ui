import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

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
        event: Event(
          cursor: SystemMouseCursors.precise,
          onPointerEnter: (e) => setState(() => point = e.localPosition),
          onPointerHover: (e) => setState(() => point = e.localPosition),
          onPointerExit: (_) => setState(() => point = null),
          onTap: (e) => setState(() => point = e.localPosition),
        ),
        style: Style(
          width: 272,
          height: 118,
          bgColor: const Color(0xffe5edff),
          color: const Color(0xff2b4779),
          borderRadius: BorderRadius.circular(14),
        ),
        child: SizedBox.expand(
          child: Stack(
            alignment: Alignment.center,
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
                    style: Style(
                      width: 10,
                      height: 10,
                      borderRadius: BorderRadius.circular(5),
                      bgColor: const Color(0xff4764d3),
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
