# Material 2 · 进度、表格与树

## 滑块驱动两种进度

拖动滑块，观察圆环、百分比和横条。它们都读同一个数值，每次变化 5 个百分点。

<flutter-preview name="m2Progress" expanded>

<<< @/../lib/examples/material2_ui/progress.dart

</flutter-preview>

`M2Slider<double>` 的范围是 0 到 100。`M2Progress` 和 `M2Progress.circle` 的 `max` 默认都是 100，所以可以直接传入 35 表示 35%。总量未知时省略 `value`；要显示缓冲进度，`buffer` 和 `value` 用相同单位。

## 表格：选择和排序

勾选「海报」，再点击「KB」表头。排序会改变文件的位置，但选中项仍应是同一个文件。也可以点表头的复选框全选。

<flutter-preview name="m2Table">

<<< @/../lib/examples/material2_ui/table.dart

</flutter-preview>

`TableController` 同时持有数据、列和选择状态。`rowKey: 'id'` 指向唯一且稳定的业务字段，不要用排序后的行号。复选列用 `type: .checkbox`，数据列用 `prop` 读取字段，允许排序的列还要设 `sort: true`。

## 树：展开、收起和选中

打开 `test`，点选 `app_test.dart`，再比较两个批量操作。点击节点和点击展开箭头是两种操作。

<flutter-preview name="m2Tree">

<<< @/../lib/examples/material2_ui/tree.dart

</flutter-preview>

`TreeItem.value` 用于定位节点，`label` 才是显示文字。`expandedKeys` 指定初始展开的目录。`TreeController` 和 `TableController` 都应由页面持有，避免每次 `build` 重建；离开页面时在 `dispose` 里释放。
