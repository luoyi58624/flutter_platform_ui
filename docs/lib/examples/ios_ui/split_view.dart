import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Pick a specimen. Edit the note and resize while it is open.
@Preview(name: 'Field journal', group: 'iOS', size: .new(764, 484))
Widget iosSplitView() => const IosApp(initialRoute: '/', home: _Journal());

void main() {
  Components.instance = const IosComponents(version: .ios26);
  runApp(App(child: iosSplitView()));
}

class _Journal extends HookWidget {
  const _Journal();

  static const _flowers = <(String, String, Color, int)>[
    ('Cosmos', 'Lake path', .new(0xffc23462), 8),
    ('Poppy', 'West bank', .new(0xffe64c28), 5),
    ('Chicory', 'Old mill', .new(0xff445dcc), 13),
    ('Dahlia', 'Hill garden', .new(0xffb03c95), 16),
  ];

  @override
  Widget build(BuildContext context) {
    // #region usage
    final notes = useState(<int, String>{});
    final selected = useState<int?>(null);
    return Div(
      style: const .new(
        vars: {
          Tokens.appBar: IosAppBarThemeData(backButtonLabel: 'Back to journal'),
        },
      ),
      child: IosNavigationSplitView<int>(
        modelValue: selected,
        sidebarTitle: 'Field journal',
        sidebarWidth: 248,
        breakpoint: 600,
        items: [
          for (final (i, plant) in _flowers.indexed)
            .new(
              value: i,
              title: plant.$1,
              subtitle: plant.$2,
              leading: CustomPaint(
                size: const .square(28),
                painter: _Petals(plant.$3, plant.$4),
              ),
            ),
        ],
        placeholder: const IosContentUnavailableView(
          title: 'Choose a flower',
          description: 'Open a page to add a field note.',
        ),
        detailBuilder: (context, i) {
          final (_, place, color, petals) = _flowers[i];
          return Scroll(
            padding: const .all(16),
            spacing: 14,
            children: [
              Div(
                style: .new(
                  height: 176,
                  alignment: .center,
                  bgColor: color.withValues(alpha: .11),
                  borderRadius: .circular(24),
                ),
                child: CustomPaint(
                  size: const .square(136),
                  painter: _Petals(color, petals),
                ),
              ),
              Input.textarea(
                value:
                    notes.value[i] ?? 'Found near the ${place.toLowerCase()}.',
                placeholder: 'Field notes',
                minLine: 3,
                maxLine: 3,
                onChanged: (text) => notes.value = {...notes.value, i: text},
              ),
            ],
          );
        },
      ),
    );
    // #endregion usage
  }
}

/// Draw the same specimen at list and page sizes.
class _Petals extends CustomPainter {
  const _Petals(this.color, this.count);
  final Color color;
  final int count;
  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    final petal = Paint();
    final width = radius * math.sin(math.pi / count) * 1.25;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    final outline = Path()
      ..moveTo(0, 0)
      ..cubicTo(-width * 1.4, -radius * .58, -width, -radius, 0, -radius)
      ..cubicTo(width, -radius, width * 1.4, -radius * .58, 0, 0);
    for (var i = 0; i < count; i++) {
      petal.color = Color.lerp(
        color,
        const .new(0xffffffff),
        i.isEven ? .06 : .32,
      )!;
      canvas.drawPath(outline, petal);
      canvas.rotate(2 * math.pi / count);
    }
    canvas.drawCircle(
      .zero,
      radius * .27,
      petal..color = const .new(0xff4e2737),
    );
    for (var i = 0; i < 12; i++) {
      canvas.drawCircle(
        .new(0, radius * .18),
        radius * .03,
        petal..color = const .new(0xffffd66f),
      );
      canvas.rotate(math.pi / 6);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Petals old) => old.color != color || old.count != count;
}
