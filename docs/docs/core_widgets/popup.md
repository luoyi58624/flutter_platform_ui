# Popup 浮层

## 跟随元素 · 点击、悬停、长按

点击或悬停 350 毫秒打开。点面板或外部关闭，试试指针从触发器移到面板。

<flutter-preview name="popupAnchor" expanded>

::: code-group

<<< @/../lib/examples/cores/anchor.dart#usage [Usage]

<<< @/../lib/examples/cores/anchor.dart#implementation [Implementation]

<<< @/../lib/examples/cores/anchor.dart [Full example]

:::

</flutter-preview>

## 跟随指针 · 查看坐标 {#pointer}

在四角分别点击或右键。面板显示本次触发位置，碰到边界会调整展开方向。

<flutter-preview name="popupPointer">

::: code-group

<<< @/../lib/examples/cores/pointer.dart#usage [Usage]

<<< @/../lib/examples/cores/pointer.dart#implementation [Implementation]

<<< @/../lib/examples/cores/pointer.dart [Full example]

:::

</flutter-preview>

## 四边定位与两端对齐

选择方位后点 Open，对比居中、起始端和末端对齐。缩窄窗口看看边缘避让。

<flutter-preview name="popupDirections">

::: code-group

<<< @/../lib/examples/cores/directions.dart#usage [Usage]

<<< @/../lib/examples/cores/directions.dart#implementation [Implementation]

<<< @/../lib/examples/cores/directions.dart [Full example]

:::

</flutter-preview>

## 手动开合 · 条件与过渡

直接点 Details 会被拦截。先选票，再打开；点面板或按 Esc 关闭。

<flutter-preview name="popupManual">

::: code-group

<<< @/../lib/examples/cores/manual.dart#usage [Usage]

<<< @/../lib/examples/cores/manual.dart#implementation [Implementation]

<<< @/../lib/examples/cores/manual.dart [Full example]

:::

</flutter-preview>

需要现成的下拉菜单或气泡？看 [Tooltip、Dropdown 和 PopupMenu](./base_widgets/menus)。
