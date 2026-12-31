import 'package:android_ui/android_ui.dart' show AndroidRippleExt;
import 'package:core_widgets/base_widgets.dart' show ButtonState, Components;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 移动端使用同一份按钮声明，替换其状态实现。
class MobileComponents extends Components {
  const MobileComponents({this.ripple = false});

  /// 是否为移动按钮添加波纹。
  final bool ripple;

  @override
  MobileButtonState createButtonState() => .new();
}

/// 移动按钮增大触控区域，按需在原按钮上挂载波纹。
class MobileButtonState extends ButtonState {
  static const _plainStyle = Style(
    alignment: .center,
    widthFactor: 1,
    minHeight: 48,
    padding: .symmetric(horizontal: 32, vertical: 12),
    borderRadius: .all(.circular(32)),
    fontSize: 16,
    fontWeight: .w600,
    color: .new(0xffffffff),
    bgColor: .new(0xff087766),
    cursor: SystemMouseCursors.click,
    onTap: .new(opacity: .7),
    onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineOffset: 3, outlineColor: .new(0xff087766))),
    onDisabled: .new(opacity: .4),
  );

  /// 波纹已提供按压反馈，不再让整颗按钮同时变淡。
  static final _rippleStyle = _plainStyle.copyWith(onTap: null);

  bool get _ripple => (Components.instance as MobileComponents).ripple;

  @override
  Style buildStyle() => widget.style ?? (_ripple ? _rippleStyle : _plainStyle);

  @override
  Widget buildButton(BuildContext context) {
    final button = super.buildButton(context) as Div;
    return _ripple ? button.withRipple() : button;
  }
}
