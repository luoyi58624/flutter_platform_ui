# Windows · 输入、搜索与命令行

## 文件名、格式与质量

修改三个字段，观察导出名称。

Fluent 样式下，非搜索的单选 `Select` 默认让已选行与触发器原位对齐，即使该值后来被禁用。面板贴近窗口边缘时只裁剪可用范围；键盘导航移动高亮，不挪动面板。指定 `placement`、启用搜索或多选时，列表改为就近显露高亮行。

<flutter-preview name="winFields">

::: code-group

<<< @/../lib/examples/win_ui/fields.dart#usage [Usage]

<<< @/../lib/examples/win_ui/fields.dart#combo [Combo box]

<<< @/../lib/examples/win_ui/fields.dart#number [Number]

<<< @/../lib/examples/win_ui/fields.dart [Full example]

:::

</flutter-preview>

## 密码、多行输入与数字步进

密码使用 `Input(obscureText: true)`，默认不能查看。Windows 通过 `WinInputThemeData(allowReveal: true)` 允许按住眼睛或 Alt+F8 临时查看。松开、移出、失焦或内容变化后恢复遮蔽。

<flutter-preview name="winFieldsMore">

::: code-group

<<< @/../lib/examples/win_ui/fields_more.dart#usage [Usage]

<<< @/../lib/examples/win_ui/fields_more.dart#textarea [Textarea]

<<< @/../lib/examples/win_ui/fields_more.dart#number [Number]

<<< @/../lib/examples/win_ui/fields_more.dart [Full example]

:::

</flutter-preview>

## 常开组合框

输入前缀或新值，用方向键切换候选，按 Enter 或双击保存。

<flutter-preview name="winSimpleCombo">

::: code-group

<<< @/../lib/examples/win_ui/simple_combo.dart#usage [Usage]

<<< @/../lib/examples/win_ui/simple_combo.dart [Full example]

:::

</flutter-preview>

## 搜索建议与命令补全

输入 Plan 过滤建议，在命令行按 Tab 补全。

<flutter-preview name="winSearch">

::: code-group

<<< @/../lib/examples/win_ui/search.dart#usage [Usage]

<<< @/../lib/examples/win_ui/search.dart#command [Command line]

<<< @/../lib/examples/win_ui/search.dart [Full example]

:::

</flutter-preview>

## 分段地址、快捷键与键帽

修改地址的最后一段，再在快捷键框按组合键。

<flutter-preview name="winKeys">

::: code-group

<<< @/../lib/examples/win_ui/keys.dart#usage [Usage]

<<< @/../lib/examples/win_ui/keys.dart#keys [Hotkey]

<<< @/../lib/examples/win_ui/keys.dart#keypad [Keycaps]

<<< @/../lib/examples/win_ui/keys.dart [Full example]

:::

</flutter-preview>
