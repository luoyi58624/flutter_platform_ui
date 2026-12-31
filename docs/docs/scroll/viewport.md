# 自定义视口

如果已经有一个完整的普通组件，用 [Scroll.single](./#single) 就能让它滚动。如果布局自己决定哪些行、列或图块需要出现，用 `Scroll.viewport`。它负责输入、惯性、滚动条、刷新和位置恢复；你的布局决定内容多大、画在哪里、哪里能点。

## 示例：可缩放的方格板 {#board}

把下方完整示例中的 `ScrollBoard` 放在有足够空间的页面里。面板有 20 列、45 行，每格起初为 40 × 40。只有 C4 是真正的子组件，其他可见格子直接绘制。斜拖可同时移动两轴；点 C4 回到起点，点固定的 Zoom in 改变格子大小。

给面板 300 × 544 的空间时，顶部按钮占 44，实际窗口为 300 × 500。初始内容是 800 × 1800，因此能向右移动 500、向下移动 1300。不能把包含按钮的 544 当作窗口高度。

<flutter-preview name="scrollBoard">

::: code-group

<<< @/../lib/examples/scroll/viewport.dart#usage [Usage]

<<< @/../lib/examples/scroll/viewport.dart#binding [Binding]

<<< @/../lib/examples/scroll/viewport.dart#layout [Layout]

<<< @/../lib/examples/scroll/viewport.dart#paint [Paint and hit test]

<<< @/../lib/examples/scroll/viewport.dart [Full example]

:::

</flutter-preview>

## 两个回调的分工 {#builders}

- `viewportBuilder(context, state)` 创建正文，`Scroll.of(context)` 就是这个 `state`。回调返回普通 Widget 树，不需要继承滚动组件的渲染类，也不接收位置对象。不要在回调里提交尺寸。
- `builder(context, viewport)` 在实际窗口外组合固定区域。示例用 `Expanded` 把按钮之外的空间交给窗口。正文的内边距、行列间隔和缓存由自定义布局管理；要随内容移动的距离应包含在内容尺寸和坐标中。

`Scroll.viewport` 不会把正文再平移一遍。若窗口只需移动已有图形，监听 `state.offset2DListenable` 后更新绘制和语义即可；若偏移决定要挂载哪些子项，跨出当前窗口时还要请求布局。不要在每次移动时重建整棵树。

## 在同一次布局中提交尺寸 {#dimensions}

每个窗口只指定一个正文渲染对象，在它的 `performLayout` 中调用 `state.applyDimensions`。三个参数的单位都是逻辑像素。

建议把提交尺寸的渲染对象作为正文根，固定装饰放到 `builder`。如果自定义容器深处更换了提交者而根节点不变，请同步更换正文根的 Key。发布模式没有 Flutter 的当前布局对象信息，宿主不能凭一组尺寸判断任意后代是否已经换人。

| 参数 | 传入值 |
| --- | --- |
| `viewportSize` | 受父级约束的实际窗口尺寸，不含固定装饰 |
| `contentSize` | 全部可滚内容的逻辑尺寸，不是已挂载部分的大小。不要重复加上宿主提供的刷新间隙 |
| `correction` | 相对本轮起点的 X/Y 偏移增量，默认零。不是绝对目标坐标 |

两个尺寸必须有限且非负，可以为零，内容也可以小于窗口。校正量必须有限，允许为负。未启用的轴不会因内容较大自动开启。读取 `state.offset2D` 得到当前布局的实时坐标；`offset2DListenable.value` 在布局校正期间可能仍是上一帧的值。

例如放大前偏移为 (80, 120)，格宽从 40 增至 60。为了仍从第 3 列、第 4 行开始，期望偏移是 (120, 180)，所以提交的校正是 **(40, 60)**。限制行程后，实际位置可能达不到期望值。

在有效布局中，返回 `true` 表示提交后的两轴偏移与提交前相同。返回 `false` 时，立即重读 `state.offset2D`，按最终位置更新本帧的窗口。示例的总尺寸不依赖可见格子，只需重新计算投影。如果新窗口的测量又改变了总尺寸，应在同一次布局中重新提交，设置收敛上限，且**不能再次加上已消费的校正量**。

不要在 build、干布局、固有尺寸查询、paint、点击处理或异步回调里调用这个方法。它们都不是有效的尺寸提交阶段；调试模式会检查提交者是否属于当前正文，以及是否有多个提交者。不要把返回 `false` 当作在其他阶段反复尝试写入的许可。按钮要定位请用 `scrollTo` 或 `jumpTo`。

## 更新和卸载 {#lifecycle}

1. `attach` 时开始监听，`detach` 时解除监听。移接到其他宿主后，`updateRenderObject` 换绑新 State。只释放自身资源，不销毁 Scroll 持有的监听对象。
2. 同一个 State 也可能切换主轴、反向或文字方向。检查 `axis` 和 `axisDirectionOf`，不要只比较 State 身份。绘制、命中和 `applyPaintTransform` 必须共用同一坐标转换，否则目标看得见却点不到，显露和语义位置也会错。
3. 换成未提交尺寸的新窗口，旧行程不再可用。首次有效提交前，`hasDimensions` 为 `false`，`dimensionsOf(axis)` 返回 `null`。仅返回一个静态 `SizedBox` 不会让宿主猜出内容范围。不要向旧 State 或已卸载的窗口补交尺寸。

已挂载的目标可以用 `state.ensureVisible(context)` 显露。冻结列遮挡、未挂载数据的定位及窗口外的选区映射，只有自定义布局知道如何处理。参看[表格按行键定位](./table#row-key)。
