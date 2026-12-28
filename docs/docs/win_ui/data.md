# Windows · 文件、表格与曲线

## 树、分栏与面包屑

选择左侧的「草稿」，点右侧路径中的「文档」返回上一级。拖动中间的分隔条，观察两侧的最小宽度限制。

<flutter-preview name="winFiles" expanded>

<<< @/../lib/examples/win_ui/files.dart

</flutter-preview>

`WinSplitView` 把用户拖动后的宽度传给 `onChanged`，父级负责更新 `extent`。`WinTree` 的 `TreeController.selectedKey` 是当前位置的唯一来源。`WinBreadcrumb` 改写同一个键，`ListenableBuilder` 只更新右侧内容。

## 详细信息视图

点「大小 (KB)」按数值排序，再拖表头的列边界调整宽度。观察排序标记的位置。

<flutter-preview name="winDetails">

<<< @/../lib/examples/win_ui/details.dart

</flutter-preview>

`WinDetailsView` 读取 `TableController`。用 `rowKey` 标记行身份，用 `TableColumn.prop` 指定数据字段。把数值保留为数字，不要先拼接单位再排序。`WinDetailsHeader.buildCell` 为表头提供排序标记；退出页面时释放控制器。

## 进度和历史曲线

拖动下方滑块。横条和圆环显示当前占用率，曲线记录最近 40 次变化。停下后曲线也会停止。

<flutter-preview name="winProgress">

<<< @/../lib/examples/win_ui/progress.dart

</flutter-preview>

`WinSlider` 给出 0 到 100 的数值。`WinProgressBar` 和 `WinProgressRing` 需要 0 到 1 的比例，传入前要除以 100。`WinHistoryChart` 默认 `maximum` 是 100，直接使用原值；按从旧到新的顺序传入列表快照。这里模拟的是用户输入，不读取系统资源。
