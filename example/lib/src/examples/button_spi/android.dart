import 'package:core_widgets/flutter_widgets.dart';

import 'button.dart';

/// Android 实现。
class AndroidButton extends Button {
  AndroidButton(super.child, super.onPressed, {super.key}) : super.base();

  @override
  Color get background => const .new(0xff6750a4);
}
