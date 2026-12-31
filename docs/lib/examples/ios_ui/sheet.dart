import 'package:core_widgets/cores.dart' show Div, Icon, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

import 'start.dart' show IosStartExample;

/// A half-height editor that expands with its list.
@Preview(name: 'Trip sheet', group: 'iOS', size: .new(408, 604))
Widget iosSheet() =>
    const IosStartExample(version: .ios26, fill: true, child: _Trip());

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosSheet()));
}

class _Trip extends HookWidget {
  const _Trip();

  static const places = [
    ('Kyoto', 'Japan', 0xffee704d),
    ('Oslo', 'Norway', 0xff1a89ee),
    ('Porto', 'Portugal', 0xffffa22d),
    ('Milan', 'Italy', 0xff745bf5),
    ('Ubud', 'Indonesia', 0xff23bb8b),
    ('Lyon', 'France', 0xffee5686),
    ('Seoul', 'South Korea', 0xff9c57da),
    ('Cairo', 'Egypt', 0xffce9341),
    ('Cusco', 'Peru', 0xff638e4e),
    ('Dublin', 'Ireland', 0xff249999),
  ];

  @override
  Widget build(BuildContext context) {
    // #region usage
    final place = useState(0);
    Future<void> edit() async {
      final saved = await CupertinoSheet.show<int>(
        context,
        detents: const {.medium, .large},
        barrierLabel: 'Dismiss',
        dragHandleLabel: 'Change height',
        builder: (_) => _Editor(initial: place.value),
      );
      if (context.mounted && saved != null) place.value = saved;
    }
    // #endregion usage

    final (city, country, color) = places[place.value];
    return Div(
      style: const .new(bgColor: .new(0xffedf6f8)),
      child: SafeArea(
        child: Scroll(
          padding: const .all(18),
          spacing: 18,
          children: [
            const Div(
              style: .new(
                fontSize: 31,
                fontWeight: .w700,
                color: .new(0xff112941),
              ),
              child: 'Trips',
            ),
            Div(
              style: const .new(
                padding: .all(20),
                borderRadius: .all(.circular(24)),
                bgColor: .new(0xff133a57),
                color: .new(0xffffffff),
              ),
              child: Column(
                crossAxisAlignment: .start,
                spacing: 5,
                children: [
                  const Div(
                    style: .new(
                      fontSize: 12,
                      fontWeight: .w600,
                      color: .new(0xff9ae5de),
                    ),
                    child: 'NEXT STOP',
                  ),
                  _Landscape(sun: Color(color)),
                  Div(
                    style: const .new(fontSize: 27, fontWeight: .w700),
                    child: city,
                  ),
                  Div(style: const .new(fontSize: 15), child: country),
                ],
              ),
            ),
            const Div(
              style: .new(
                color: .new(0xff294d62),
                fontSize: 16,
                fontWeight: .w500,
              ),
              child: 'Sep 12 – 18  ·  6 nights',
            ),
            Button(
              variant: .flat,
              block: true,
              onTap: (_) => edit(),
              child: 'Edit trip',
            ),
          ],
        ),
      ),
    );
  }
}

class _Editor extends HookWidget {
  const _Editor({required this.initial});

  final int initial;

  @override
  Widget build(BuildContext context) {
    final draft = useState(initial);
    return Column(
      children: [
        Padding(
          padding: const .fromLTRB(12, 0, 12, 10),
          child: Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              Flexible(
                flex: 3,
                child: Button(
                  onTap: (_) => CupertinoSheet.pop(context),
                  child: 'Cancel',
                ),
              ),
              Flexible(
                flex: 2,
                child: Button(
                  variant: .flat,
                  onTap: (_) => CupertinoSheet.pop(context, draft.value),
                  child: 'Save',
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Scroll(
            primary: false,
            children: [
              CupertinoListSection(
                header: 'Destination',
                children: [
                  for (final (i, (city, country, color))
                      in _Trip.places.indexed)
                    CupertinoListTile(
                      leading: Div(
                        style: .new(
                          width: 14,
                          height: 14,
                          borderRadius: .circular(7),
                          bgColor: Color(color),
                        ),
                      ),
                      title: city,
                      subtitle: country,
                      selected: draft.value == i,
                      showChevron: false,
                      trailing: draft.value == i
                          ? const Icon.svg(
                              '<svg viewBox="0 0 20 20"><path d="m3 10 5 5 9-11" fill="none" '
                              'stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/></svg>',
                            )
                          : null,
                      onTap: (_) => draft.value = i,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Landscape extends StatelessWidget {
  const _Landscape({required this.sun});

  final Color sun;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 96,
    width: double.infinity,
    child: CustomPaint(painter: _Hills(sun)),
  );
}

class _Hills extends CustomPainter {
  const _Hills(this.sun);
  final Color sun;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final ink = Paint()..color = sun;
    canvas.drawCircle(.new(width * .7, 38), 27, ink);
    ink.color = const .new(0xffa4dbea);
    for (final (x, y, r) in [
      (.06, 42.0, 1.2),
      (.21, 25.0, 1.8),
      (.38, 13.0, 1.0),
      (.48, 28.0, 1.4),
      (.9, 19.0, 1.5),
    ]) {
      canvas.drawCircle(.new(width * x, y), r, ink);
    }
    canvas.drawPath(
      Path()
        ..moveTo(0, 88)
        ..quadraticBezierTo(width * .42, -8, width, 72)
        ..lineTo(width, 88)
        ..close(),
      ink..color = const .new(0xff328a9e),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 88)
        ..cubicTo(width * .34, 112, width * .67, 28, width, 48)
        ..lineTo(width, 88)
        ..close(),
      ink..color = const .new(0xff75dfc8),
    );
  }

  @override
  bool shouldRepaint(_Hills oldDelegate) => oldDelegate.sun != sun;
}
