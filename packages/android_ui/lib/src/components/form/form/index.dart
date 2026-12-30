import 'package:core_widgets/base_widgets.dart' as base show Form, FormState;

part 'm2.dart';
part 'm3.dart';

/// 字段注册、校验、重置和提交直接使用基础表单，外观交给 AndroidFormItem。
typedef AndroidForm = base.Form;

/// 通过 GlobalKey 或 AndroidForm.of(context) 访问表单。
typedef AndroidFormState = base.FormState;
