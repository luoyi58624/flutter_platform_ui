part of 'index.dart';

extension on ControlSkin {
  _BarColors _win7Bar(bool outlined) =>
      (fill: const .new(0xff0eac18), edge: edge, line: outlined || contrast ? 1 : 0, rounded: true);
}
