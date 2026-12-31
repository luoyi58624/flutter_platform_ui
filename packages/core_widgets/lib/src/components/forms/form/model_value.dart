import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart';

import 'form.dart' show Form, FormState, FormItem;

/// 表单值 mixin：组件保持普通 [ModelValue] 基类，混入本 mixin 后即可接入表单。
///
/// 必须排在 [ModelValueMixin] 之后。表单接管时：
///
/// - 初始值取自 `FormState.formData[prop]`，在 `initState` 里就确定，自己持有状态的组件（例如编辑器）首帧即可显示；
/// - 用户改值经 [setValue] 成功写回 Map（[FormState.setField]）后，再更新字段状态并通知 onChanged；
/// - 表单数据被外部改动（`reset`、`setField`）后经 [receiveValue] 同步进组件，不触发 onChanged。
mixin FormModelValueMixin<T extends ModelValue<D>, D> on State<T>, ModelValueMixin<T, D> {
  /// 当前绑定的表单。使用自身值通道时为 null。
  FormState? get formState => _form;
  FormState? _form;

  /// 当前绑定的表单字段名。使用自身值通道时为 null。
  String? get formProp => _prop;
  String? _prop;

  /// 是否由表单接管：在 [FormItem] 内，且自己没传 value / modelValue。
  @protected
  bool get formBound => _form != null && _prop != null && !_hasOwnValue(widget);

  /// 当前字段的错误文本。
  @protected
  String? get formError => formBound ? _form!.errorMessages[_prop!] : null;

  /// 把 Map 里的裸值转成 D；JSON 里的 `int` 喂给 `double` 组件时覆写它。
  @protected
  D? coerceFormValue(Object? raw) => raw is D ? raw : null;

  /// 表单接管时以 Map 里的值作为初始值，Map 里没有可用的值时沿用组件自己的默认值。
  @override
  D get initialValue {
    return formBound ? _readFormValue() : super.initialValue;
  }

  /// 已确认的值先写回表单，再按原值通道更新；异步宿主在成功前不调用此方法。
  @override
  void commitValue(D next) {
    if (formBound) _form!.setField(_prop!, next);
    super.commitValue(next);
    if (formBound) _form!.recheckError(_prop!);
  }

  @override
  void initState() {
    // 初始值要在这里确定，此时还不能订阅祖先，只做查找；订阅放到 didChangeDependencies。
    _bindFromContext(listen: false);
    super.initState();
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 从显式值切回表单时，祖先可能一直没变，需要主动建立依赖。
    if (_hasOwnValue(oldWidget) == _hasOwnValue(widget)) return;
    _bindFromContext(listen: true);
    _receiveFormValue();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bindFromContext(listen: true);
    _receiveFormValue();
  }

  @override
  void dispose() {
    _bind(null, null);
    super.dispose();
  }

  bool _hasOwnValue(T field) => field.value != null || field.modelValue != null;

  void _bindFromContext({required bool listen}) {
    if (_hasOwnValue(widget)) {
      _bind(null, null);
      return;
    }
    final prop = FormItem.maybeOf(context, listen: listen)?.prop;
    _bind(prop == null ? null : Form.maybeOf(context, listen: listen, prop: prop), prop);
  }

  /// reset 或同帧外部赋值后，旧编辑器尚未重建，不能用迟到的候选覆盖表单。
  @protected
  bool get hasCurrentFormValue => formBound && value == _readFormValue();

  void _receiveFormValue() {
    if (formBound) receiveValue(_readFormValue());
  }

  D _readFormValue() {
    final raw = _form!.formData[_prop!];
    if (raw == null && null is D) return null as D;
    return coerceFormValue(raw) ?? defaultValue;
  }

  void _bind(FormState? form, String? prop) {
    final key = form == null ? null : prop;
    if (identical(form, _form) && key == _prop) return;
    _form?.unregisterField(_prop!, this);
    _form = form;
    _prop = key;
    form?.registerField(key!, this);
  }
}
