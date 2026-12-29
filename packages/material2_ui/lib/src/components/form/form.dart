import 'package:core_widgets/base_widgets.dart' as base show Form, FormState;

/// 字段注册、校验、重置和提交直接使用基础表单，外观交给 M2FormItem。
typedef M2Form = base.Form;

/// 通过 GlobalKey 或 M2Form.of(context) 访问表单。
typedef M2FormState = base.FormState;
