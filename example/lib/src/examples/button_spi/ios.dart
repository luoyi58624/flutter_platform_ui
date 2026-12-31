import 'package:core_widgets/flutter_widgets.dart';

import 'button.dart';

/// iOS 实现，额外支持自定义强调色。
class IosButton extends Button {
  IosButton(super.child, super.onPressed, {super.key, this.tint = const .new(0xff0067d8)}) : super.base();

  final Color tint;

  @override
  Color get background => tint;
}
