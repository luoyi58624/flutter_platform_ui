import 'package:android_ui/android_ui.dart' show AndroidRippleExt;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'button.dart';

/// 移动端使用同一份按钮声明，替换其状态实现。
class MobileComponents extends PlatformComponents {
  const MobileComponents({this.ripple = false});

  /// 是否为移动按钮添加波纹。
  final bool ripple;

  @override
  MobileButtonState createButtonState() => .new();
}

/// 移动按钮增大触控区域，按需在原按钮上挂载波纹。
class MobileButtonState extends ButtonState {
  /// 直接读取当前移动端的配置，不在按钮里保存副本。
  bool get ripple {
    final components = PlatformComponents.instance;
    return components is MobileComponents && components.ripple;
  }

  @override
  Widget decorate(Div button) => ripple ? button.withRipple() : button;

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

  @override
  Style get defaultStyle => ripple ? _rippleStyle : _plainStyle;
}
