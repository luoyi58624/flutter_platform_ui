import 'package:core_widgets/base_widgets.dart' as base;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 公共包只认识 Button，不导入任何平台实现。
abstract class Button extends base.Button {
  /// 模拟实现包注册的构造函数。
  static late Button Function(Widget child, VoidCallback onPressed) create;

  factory Button({required Widget child, required VoidCallback onPressed}) => create(child, onPressed);

  /// 点击和布局只写一次，子类只提供外观差异。
  Button.base(Widget child, VoidCallback onPressed, {super.key}) : super(child: child, onTap: (_) => onPressed());

  /// 由具体平台决定按钮底色。
  Color get background;

  @override
  Style get defaultStyle => .new(
    bgColor: background,
    color: const .new(0xffffffff),
    padding: const .symmetric(horizontal: 24, vertical: 12),
    borderRadius: .circular(12),
    cursor: SystemMouseCursors.click,
    onTap: const .new(opacity: .7),
  );
}
