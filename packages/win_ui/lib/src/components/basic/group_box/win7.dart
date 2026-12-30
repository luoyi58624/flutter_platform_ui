part of 'index.dart';

extension on ControlSkin {
  Widget get _win7Frame => Div(
    style: .new(
      border: .all(borderColor: contrast ? ink : .new(dark ? 0xff666666 : 0xffd1d1d1)),
      borderRadius: .circular(3),
    ),
  );
}
