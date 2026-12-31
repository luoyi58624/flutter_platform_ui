import 'package:core_widgets/cores.dart' show Div, Stack, Positioned;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:ios_ui/ios_ui.dart';

/// Swipe the gallery, or slide along the dots and release.
@Preview(name: 'Poster gallery', group: 'iOS', size: .new(382, 452))
Widget iosPages() => const CupertinoApp(
  initialRoute: '/',
  home: CupertinoPageScaffold(
    navigationBar: CupertinoNavigationBar(middle: 'Prints'),
    child: _Gallery(),
  ),
);

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosPages()));
}

class _Gallery extends StatelessWidget {
  const _Gallery();

  static const _prints = [
    ('Orbit', Color(0xff313272), Color(0xffbdb1ff)),
    ('Pulse', Color(0xff8e3145), Color(0xffffbd9e)),
    ('Drift', Color(0xff044c4b), Color(0xff9de7c1)),
    ('Halo', Color(0xff4d3264), Color(0xffffb1ee)),
    ('Dawn', Color(0xff934110), Color(0xffffd08e)),
  ];

  @override
  Widget build(BuildContext context) {
    // #region usage
    return CupertinoPageView.builder(
      itemCount: _prints.length,
      semanticLabel: 'Prints',
      itemBuilder: (_, i) {
        final (title, ink, light) = _prints[i];
        return Padding(
          padding: const .fromLTRB(16, 12, 16, 4),
          child: Div(
            style: .new(
              bgColor: ink,
              color: light,
              clipBehavior: .antiAlias,
              borderRadius: .circular(22),
            ),
            child: Stack(
              fit: .expand,
              children: [
                CustomPaint(painter: _Orbits(light, i)),
                Positioned(
                  left: 18,
                  top: 16,
                  child: Div(
                    style: const .new(fontSize: 14, fontWeight: .w600),
                    child: '0${i + 1} / 05',
                  ),
                ),
                Positioned(
                  left: 18,
                  bottom: 14,
                  child: Div(
                    style: const .new(fontSize: 32, fontWeight: .w700),
                    child: title,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    // #endregion usage
  }
}

class _Orbits extends CustomPainter {
  const _Orbits(this.color, this.index);
  final Color color;
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide;
    final center = Offset(size.width * (.7 - .065 * index), size.height * .45);
    final paint = Paint()..color = color;
    canvas.drawCircle(center, unit * .18, paint);
    paint.style = .stroke;
    for (var i = 0; i < 9; i++) {
      paint.strokeWidth = unit * (.024 - i * .0023);
      canvas.drawCircle(
        center.translate(unit * i * .015, unit * i * -.006),
        unit * (.23 + i * .048),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Orbits old) => index != old.index || color != old.color;
}
