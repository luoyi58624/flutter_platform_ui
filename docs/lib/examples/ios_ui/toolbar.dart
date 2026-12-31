import 'dart:ui' as ui show Gradient;

import 'package:core_widgets/cores.dart' show Div, Positioned, Stack;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:ios_ui/ios_ui.dart';

/// Slide across the editing tools to change an illustrated postcard.
@Preview(name: 'Postcard tools', group: 'iOS', size: .new(402, 420))
Widget iosToolbar() => const CupertinoApp(
  initialRoute: '/',
  home: CupertinoPageScaffold(child: _Postcard()),
);

void main() {
  Components.instance = const CupertinoComponents(version: .ios26);
  runApp(App(child: iosToolbar()));
}

class _Postcard extends HookWidget {
  const _Postcard();

  @override
  Widget build(BuildContext context) {
    // #region usage
    final warm = useState(true);
    final flipped = useState(false);
    final grid = useState(false);
    final tools = CupertinoToolbar(
      itemExtent: 65,
      moreLabel: 'More',
      items: [
        .new(
          label: 'Warm',
          selected: warm.value,
          onPressed: () => warm.value = true,
        ),
        .new(
          label: 'Cool',
          selected: !warm.value,
          onPressed: () => warm.value = false,
        ),
        const .spacer(),
        .new(
          label: 'Flip',
          selected: flipped.value,
          onPressed: () => flipped.value = !flipped.value,
        ),
        .new(
          label: 'Grid',
          selected: grid.value,
          onPressed: () => grid.value = !grid.value,
        ),
      ],
    );
    // #endregion usage

    return Stack(
      fit: .expand,
      children: [
        CustomPaint(painter: _Coast(warm.value, flipped.value, grid.value)),
        Positioned(
          left: 24,
          top: 28,
          right: 20,
          child: Div(
            style: const .new(
              fontSize: 27,
              fontWeight: .w700,
              color: .new(0xffffffff),
            ),
            child: warm.value ? 'Dusk' : 'Dawn',
          ),
        ),
        Positioned(left: 0, right: 0, bottom: 12, child: tools),
      ],
    );
  }
}

class _Coast extends CustomPainter {
  const _Coast(this.warm, this.flipped, this.grid);

  final bool warm, flipped, grid;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (flipped) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          .zero,
          .new(0, h),
          warm
              ? const [.new(0xff8e6a99), .new(0xffff9378), .new(0xffffdf9a)]
              : const [.new(0xff39509e), .new(0xff76c6ea), .new(0xffbafff6)],
          const [0, .46, 1],
        ),
    );
    canvas.drawCircle(
      .new(w * .69, h * .39),
      w * .108,
      Paint()..color = const .new(0xfffff4cc),
    );
    for (var i = 0; i < 3; i++) {
      final y = h * (.56 + .156 * i);
      final ridge = Path()
        ..moveTo(0, y)
        ..cubicTo(w * .24, y - h * .29, w * .46, y + h * .27, w, y - h * .10)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(
        ridge,
        Paint()
          ..color = (const <Color>[
            .new(0xff88689d),
            .new(0xff514e8a),
            .new(0xff253361),
          ])[i],
      );
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    if (grid) {
      final line = Paint()
        ..color = const .new(0x90ffffff)
        ..strokeWidth = .75;
      for (final t in [1 / 3, 2 / 3]) {
        canvas.drawLine(.new(w * t, 0), .new(w * t, h), line);
        canvas.drawLine(.new(0, h * t), .new(w, h * t), line);
      }
    }
  }

  @override
  bool shouldRepaint(_Coast old) =>
      old.warm != warm || old.flipped != flipped || old.grid != grid;
}
