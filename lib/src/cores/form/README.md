# Form

从 `package:base_ui/base_ui.dart` 导入表单、校验规则和模型值类型。`ElForm` 用一个就地读写的 Map 管理字段值，`ElFormItem` 按 `prop` 接入字段并布局标签、控件与校验信息。

## 最小用法

下面使用[自定义通用字段](#自定义通用字段)中的 `CounterField`，点击计数器增加数量。

```dart
final data = <String, dynamic>{'count': 0};

ElForm(
  model: data,
  labelWidth: 80,
  rules: {
    'count': [ElRangeFormRule(min: 1, message: '数量不能小于 1')],
  },
  child: Builder(
    builder: (context) => Column(
      children: [
        ElFormItem(prop: 'count', label: '数量', child: CounterField()),
        ElView(
          event: ElEvent(onTap: (_) {
            final form = ElForm.of(context);
            if (form.validate()) debugPrint('${form.formData}');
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

字段组件由表单接管时，用户改值会先通过 `ElFormState.setField` 写回 `model`，成功后再更新字段状态并通知 `onChanged`。模型拒绝写入时会抛出 `ArgumentError`，字段的业务值保持原样，`onChanged` 不会触发。外部代码也可以用同一个方法写值并刷新表单。

```dart
final form = ElForm.of(context);
form.setField('count', 2);
```

`form.formData` 就是当前 `ElForm.model`。可用 `setField` 刷新同名字段的所有绑定组件，其他字段不会因为这次写入而刷新。`reset()` 会恢复当前模型接入时的浅拷贝，并清除全部校验错误。

## 字段绑定

表单字段通过 `ElFormItem(prop: ...)` 提供上下文。字段组件继承普通 `ElModelValue<D>`，State 同时混入 `ElModelValueMixin` 与 `ElFormModelValueMixin`：

- 在 `ElFormItem` 内且没有自传 `value` / `modelValue` 时，值从 `ElForm.model[prop]` 读取，`setValue` 写回表单；
- 提供非 null 的 `value` 或 `modelValue` 时使用自身的双向绑定。首次挂载跳过表单查找和订阅，从表单切到显式值时注销字段并清理引用。
- 没放进 `ElFormItem` 时同样按普通组件工作；
- `coerceFormValue` 用于把 Map 中的裸值转换成字段类型，例如 JSON 的 `int` 转 `double`。

已经迁移到这套 State 值通道的字段可以直接放进 `ElFormItem`。旧的 Hook 版表单值基类、输入专用表单基类和 `ElFormModelValue` 标记基类都已移除。

## ElFormState API

在表单子树内通过 `ElForm.of(context)` 获取：

| API | 用途 |
| --- | --- |
| formData | 当前 `ElForm.model` |
| setField(prop, value) | 就地修改一个字段并刷新表单 |
| validate() | 同步校验全部已注册字段，返回是否全部通过 |
| reset() | 恢复当前模型接入时的字段值并清除错误 |
| clearValidate() | 清除全部校验错误 |
| errorMessages | 当前校验错误的实时只读视图，key 是 `prop` |
| fields | 当前已注册字段 `prop` 的实时只读视图 |

`ElForm.of` 的 context 必须来自表单子树；与 `ElForm` 同层构建时用 `Builder` 向下转发 context。

## 规则与布局

```dart
ElFormRule(
  message: '必须以 A 开头',
  validator: (_, value) => value is String && value.startsWith('A'),
);
ElRangeFormRule(min: 2, max: 20, message: '长度为 2～20');
```

| 配置 | 说明 |
| --- | --- |
| ElForm.rules | 按 `prop` 配置规则；当前只有表单级规则 |
| ElRequiredFormRule | null、空白字符串、空集合、空 Map 不通过 |
| ElRangeFormRule | 字符串/集合/Map 比长度，数字比大小 |
| validate() | 每个已注册字段按顺序执行规则，遇到第一条失败即记录该字段错误 |
| labelWidth / labelPosition / labelSuffix | 统一标签布局；位置 left / right / top，Item 可覆盖宽度和位置 |
| Item.required | 只控制必填星号；null 时根据 `ElForm.rules` 中是否含 `ElRequiredFormRule` 自动推导 |
| Item.error | 外部错误文本，非 null 时优先显示 |
| Item.style / labelStyle / errorStyle | 覆盖字段、标签和错误文案样式 |

规则校验是同步的，不包含异步 validator。`ElFormItem` 不提供独立的 `rules` 参数。

## 表单项样式

表单项不依赖组件预设。通过祖先 `ElView` 的变量统一配置样式，实例的 `style`、`labelStyle` 和 `errorStyle` 按属性覆盖对应变量。错误悬挂在控件下方，不占布局高度，可用表单项下边距留出提示空间。必填标记只复用错误颜色。

```dart
ElView(
  style: const ElStyle(vars: {
    ElForm.$itemStyle: ElStyle(margin: EdgeInsets.only(bottom: 20)),
    ElForm.$itemLabelStyle: ElStyle(fontSize: 14),
    ElForm.$itemErrorStyle: ElStyle(fontSize: 12, color: Color(0xffc62828)),
  }),
  child: ElForm(
    model: data,
    child: const ElFormItem(prop: 'count', label: '数量', child: CounterField()),
  ),
)
```

## 自定义通用字段

```dart
import 'package:base_ui/base_ui.dart';

class CounterField extends ElModelValue<int> {
  const CounterField({super.key, super.value, super.modelValue, super.onChanged});

  @override
  State<CounterField> createState() => _CounterFieldState();
}

class _CounterFieldState extends State<CounterField>
    with ElModelValueMixin<CounterField, int>, ElFormModelValueMixin<CounterField, int> {
  @override
  int get defaultValue => 0;

  @override
  Widget build(BuildContext context) => ElView(
    event: ElEvent(onTap: (_) => setValue(value + 1)),
    child: '数量：$value',
  );
}
```

放进 `ElFormItem(prop: 'count', child: CounterField())`，并预置 `{'count': 0}`，即可读取表单值、写回表单并参与校验。独立使用时可传 `value` 或 `modelValue`。字段内部可以通过受保护的 `formError` 读取校验错误。错误文本和动画由 `ElFormItem` 负责。

[表单](index.dart) · [表单项](item.dart) · [字段绑定](model_value.dart) · [校验规则](rule.dart)

## 相关测试

[表单验证和字段绑定](../../../../test/src/cores/form/form_test.dart)
