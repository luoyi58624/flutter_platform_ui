import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Form, FormLabelPosition, FormItem;

import '../input/appearance.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 表单项。基础 [FormItem] 负责标签位置、必填标记、字段作用域和唯一错误槽。
class const AndroidFormItem({
  super.key,
  final String? prop,
  final String? label,
  final double? labelWidth,
  final FormLabelPosition? labelPosition,
  final bool? required,
  final String? error,

  /// 覆盖 [Tokens.formItem] 的默认密度。
  final bool? compact,
  final Style? style,
  final Style? labelStyle,
  final Style? errorStyle,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => _buildM2(context);
}
