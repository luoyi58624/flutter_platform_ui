import 'package:core_widgets/cores.dart'
    show Div, Scroll, VirtualGrid, VirtualMasonry;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;

import '../picker.dart';

/// Grid and masonry.
@Preview(name: 'Grid and masonry', group: 'Scroll', size: .new(640, 348))
Widget scrollTiles() => const ScrollTiles();

class const ScrollTiles({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Picker(
    const ['Grid', 'Masonry'],
    (mode) => SizedBox(
      height: 210,
      child: Scroll(
        key: ValueKey(mode),
        children: <Widget>[
          if (mode == 0)
            // #region grid
            VirtualGrid.builder(
              itemCount: 1000,
              crossAxisCount: 3,
              mainAxisExtent: 64,
              spacing: 8,
              itemBuilder: tile,
            )
          // #endregion grid
          else
            // #region masonry
            VirtualMasonry.builder(
              itemCount: 1000,
              crossAxisCount: 3,
              spacing: 8,
              itemBuilder: tile,
            ),
          // #endregion masonry
        ],
      ),
    ),
  );

  // #region tile
  Widget tile(BuildContext context, int i) => Div(
    style: .new(
      height: 44.0 + (i * 3 % 5) * 16,
      alignment: .center,
      borderRadius: .circular(10),
      bgColor: const .new(0xffdceeff),
      color: const .new(0xff205694),
    ),
    child: '${i + 1}',
  );
  // #endregion tile
}
