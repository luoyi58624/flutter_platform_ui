# Form

从 `package:core_widgets/base_widgets.dart` 导入表单和校验规则，从 `package:core_widgets/widgets.dart` 导入模型值类型，样式和编辑容器分别从 `package:core_widgets/style.dart`、`package:core_widgets/cores.dart` 导入。`Form` 用一个就地读写的 Map 管理字段值，`FormItem` 按 `prop` 接入字段并布局标签、控件与校验信息。

## 最小用法

下面使用[自定义通用字段](#自定义通用字段)中的 `CounterField`，点击计数器增加数量。

```dart
final data = <String, dynamic>{'count': 0};

Form(
  model: data,
  labelWidth: 80,
  rules: {
    'count': [RangeFormRule(min: 1, message: '数量不能小于 1')],
  },
  child: Builder(
    builder: (context) => Column(
      children: [
        FormItem(prop: 'count', label: '数量', child: CounterField()),
        Div(
          event: .new(onTap: (_) {
            final form = Form.of(context);
            if (form.submit()) debugPrint('${form.formData}');
          }),
          child: '提交',
        ),
      ],
    ),
  ),
);
```

`model` 是表单字段的数据源。请传入能接收各字段值的可写 Map，例如 `<String, dynamic>{'count': 0}`。传入另一个 Map 实例时，表单会以新实例接入时的字段值作为重置基准。`prop` 对应的字段应提前放入 Map，值的类型要与字段组件匹配。

## 数据写入与刷新

字段组件由表单接管时，用户改值会先通过 `FormState.setField` 写回 `model`，成功后再更新字段状态并通知 `onChanged`。模型拒绝写入时会抛出 `ArgumentError`，字段的业务值保持原样，`onChanged` 不会触发。外部代码也可以用同一个方法写值并刷新表单。

```dart
final form = Form.of(context);
form.setField('count', 2);
```

`form.formData` 就是当前 `Form.model`。可用 `setField` 刷新同名字段的所有绑定组件，其他字段不会因为这次写入而刷新。`reset()` 会恢复当前模型接入时的浅拷贝，并清除全部校验错误。

## 字段绑定

表单字段通过 `FormItem(prop: ...)` 提供上下文。字段组件继承普通 `ModelValue<D>`，State 同时混入 `ModelValueMixin` 与 `FormModelValueMixin`：

- 在 `FormItem` 内且没有自传 `value` / `modelValue` 时，值从 `Form.model[prop]` 读取，`setValue` 写回表单；
- 提供非 null 的 `value` 时由父级控制，用户操作只请求改变；提供 `modelValue` 时自动双向绑定，不需要手动监听 `onChanged`。两种方式都跳过表单查找和订阅，从表单切换过来时注销字段并清理引用。
- 没放进 `FormItem` 时同样按普通组件工作；
- `coerceFormValue` 用于把 Map 中的裸值转换成字段类型，例如 JSON 的 `int` 转 `double`。

已经迁移到这套 State 值通道的字段可以直接放进 `FormItem`。旧的 Hook 版表单值基类、输入专用表单基类和 `ElFormModelValue` 标记基类都已移除。

## FormState API

在表单子树内通过 `Form.of(context)` 获取：

| API | 用途 |
| --- | --- |
| formData | 当前 `Form.model` |
| setField(prop, value) | 就地修改一个字段并刷新表单 |
| validate() | 只校验已写入的模型值，不打断组字或改变焦点 |
| submit() | 显式确认输入中的草稿再校验；成功后可直接读取 formData，失败则显露出错项 |
| reset() | 恢复当前模型接入时的字段值并清除错误 |
| clearValidate() | 清除全部校验错误 |
| errorMessages | 当前校验错误的实时只读视图，key 是 `prop` |
| fields | 当前已注册字段 `prop` 的实时只读视图 |

`Form.of` 的 context 必须来自表单子树；与 `Form` 同层构建时用 `Builder` 向下转发 context。

## 提交和编辑的边界

- 保存按钮调用 `form.submit()`，不必先失焦、等待一帧或持有每个编辑器的 GlobalKey。确认输入法候选时仍遵循编辑器的格式化、长度和变更回调约定。只读检查使用 `validate()`，取消操作不调用 `submit()`。
- 数字输入允许暂时键入 `-`、`.`、`1.`。前两者不能提交，即使模型里仍有旧数字，也会保留当前草稿并报错；空文本由必填规则决定。显式提交按当前可解析的数值校验，**不会先舍入或钳制**。需要整数的场景应声明整数规则。Tab 离开或点击步进仍按 InputNumber 的既有规则规整，随后提交的是规整后的值。
- 提交会先确认全部可提交编辑，再运行规则。优先显露未完成的数字，其次按注册顺序显露第一项错误；可编辑的输入框同时接焦。重置、切换模型、同帧外部新值优先于旧候选。
- 出错的选项组会尝试聚焦可用选项，键盘提交可以直接按空格修正。首错持焦时，软键盘或窗口变化会重新显露该项；用户自行滚动不回弹，焦点移出或错误清除后停止跟随。一个字段同时关联多个表单项时，只由定位到的那一项主动播报。
- 换绑字段、换用另一份模型或执行 `reset()` 会隔离旧记录的撤销历史。要在同一份记录中更新一个字段并允许撤销，用 `setField`；详见[编辑与组字](../../../cores/editable/README.md)。
- 表单不是事务，不会因另一字段失败回滚已确认值。编辑弹窗应像[成员编辑](../../../../../../android_ui/example/lib/src/examples/table.dart)一样绑定独立草稿，保存成功后才合并到原数据。

## 规则与布局

```dart
FormRule(
  message: '必须以 A 开头',
  validator: (_, value) => value is String && value.startsWith('A'),
);
RangeFormRule(min: 2, max: 20, message: '长度为 2～20');
```

| 配置 | 说明 |
| --- | --- |
| Form.rules | 按 `prop` 配置规则；当前只有表单级规则 |
| RequiredFormRule | null、空白字符串、空集合、空 Map 不通过 |
| RangeFormRule | 字符串/集合/Map 比长度，数字比大小 |
| validate() | 每个已注册字段按顺序执行规则，遇到第一条失败即记录该字段错误 |
| labelWidth / labelPosition / labelSuffix | 统一标签布局；位置 left / right / top，Item 可覆盖宽度和位置 |
| Item.required | 只控制必填星号；null 时根据 `Form.rules` 中是否含 `RequiredFormRule` 自动推导 |
| Item.error | 外部错误文本，非 null 时优先显示 |
| FormItem.style / Tokens.formItem | 覆盖字段、标签和错误文案样式 |

规则校验是同步的，不包含异步 validator。`FormItem` 不提供独立的 `rules` 参数。

## 表单项样式

基础实现中，`FormItem.style` 控制整行，标签和错误提示由 `Tokens.formItem` 中的 `FormItemThemeData.labelStyle` 与 `errorStyle` 分别控制。错误提示默认显示在控件下方，不占布局高度；默认整行样式留有 20 的下边距，自定义整行样式时请按需预留。必填标记只复用错误提示的颜色。

```dart
Form(
  model: data,
  child: const FormItem(
    prop: 'count',
    label: '数量',
    style: .new(
      margin: .only(bottom: 20),
      vars: {
        Tokens.formItem: FormItemThemeData(
          labelStyle: .new(fontSize: 14),
          errorStyle: .new(fontSize: 12, color: .new(0xffc62828)),
        ),
      },
    ),
    child: CounterField(),
  ),
);
```

## 自定义通用字段

```dart
import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart';

class const CounterField({super.key, super.value, super.modelValue, super.onChanged}) extends ModelValue<int> {
  @override
  State<CounterField> createState() => _CounterFieldState();
}

class _CounterFieldState extends State<CounterField>
    with ModelValueMixin<CounterField, int>, FormModelValueMixin<CounterField, int> {
  @override
  int get defaultValue => 0;

  @override
  Widget build(BuildContext context) => Div(
    event: .new(onTap: (_) => setValue(value + 1)),
    child: '数量：$value',
  );
}
```

放进 `FormItem(prop: 'count', child: CounterField())`，并预置 `{'count': 0}`，即可读取表单值、写回表单并参与校验。独立使用时可传 `value` 或 `modelValue`。字段内部可以通过受保护的 `formError` 读取校验错误。错误文本和动画由 `FormItem` 负责。

[表单](form.dart) · [表单项](item.dart) · [字段绑定](model_value.dart) · [校验规则](rule.dart)

## 相关测试

[表单验证和字段绑定](../../../../../test/src/base_widgets/forms/form_test.dart)
