import 'package:core_widgets/base_widgets.dart' as base show Form, FormState;
import 'package:core_widgets/flutter_widgets.dart' show BuildContext;

/// Material 表单。字段注册、校验、焦点与模型更新由基础表单统一处理。
///
/// 将 [model] 传给表单，在子树中用 `M2FormItem(prop: 'name', child: M2Input())`
/// 绑定字段。提交时调用 [of] 或通过 `GlobalKey<M2FormState>` 获取状态并校验。
class M2Form extends base.Form {
  const M2Form({
    super.key,
    required super.model,
    super.rules,
    super.labelWidth,
    super.labelPosition,
    super.labelSuffix,
    required super.child,
  });

  /// 获取最近的表单状态，适合从表单内的按钮触发校验或重置。
  static M2FormState of(BuildContext context) => base.Form.of(context);

  /// 查找可选的表单状态；开启 [listen] 后可用 [prop] 只监听一个字段。
  static M2FormState? maybeOf(BuildContext context, {bool listen = false, String? prop}) =>
      base.Form.maybeOf(context, listen: listen, prop: prop);
}

/// 表单的命令和只读状态；不重复维护模型与校验结果。
typedef M2FormState = base.FormState;
