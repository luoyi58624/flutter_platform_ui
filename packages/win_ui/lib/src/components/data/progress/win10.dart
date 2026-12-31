part of 'index.dart';

extension on ControlSkin {
  _BarColors _win10Bar(BuildContext context, bool outlined) {
    final native = classic && outlined;
    return (
      fill: native ? const .new(0xff06b025) : accent,
      edge: native && !dark ? const .new(0xffbcbcbc) : edge,
      line: native
          ? lineExtent(context)
          : outlined || contrast
          ? 1
          : 0,
      rounded: false,
    );
  }
}
