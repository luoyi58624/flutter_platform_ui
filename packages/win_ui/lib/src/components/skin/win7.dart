part of 'index.dart';

const _win7Edges = (
  outline: Color(0xff898989),
  control: BorderRadius.all(.circular(3)),
  tab: BorderRadius.vertical(top: .circular(3)),
  bubble: BorderRadius.all(.circular(5)),
  row: StyleOptions(physicalPixels: true, snapDecoration: false, isAntiAlias: true),
  tree: null,
);

/// Aero 的内缘高光、凹陷与虚线焦点框。
extension on ControlSkin {
  List<BoxShadow> _bevel(bool pressed) {
    final highlight = Color(dark ? 0x35ffffff : 0xbfffffff);
    final shade = Color(dark ? 0x70000000 : 0x3b000000);
    return .unmodifiable(<BoxShadow>[
      .new(color: pressed ? shade : highlight, offset: const .new(1, 1), inset: true),
      .new(color: pressed ? highlight : shade, offset: const .new(-1, -1), inset: true),
    ]);
  }

  Style get _win7Focus => .new(
    outline: .new(outlineColor: ink, outlineStyle: .dotted, outlineWidth: contrast ? 2 : 1, outlineOffset: 1),
  );
}
