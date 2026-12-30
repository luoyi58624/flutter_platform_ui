part of 'index.dart';

extension on ControlSkin {
  core.Style get _win10Tip => _tip(.new(dark ? 0xff303030 : 0xfff9f9f9));
  BorderRadius get _win10Link => .circular(classic ? 0 : 1);
}
