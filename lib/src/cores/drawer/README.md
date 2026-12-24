# Drawer

用 `Drawer.show<T>(context, child: ...)` 在最近的导航器打开抽屉。通过
`Navigator.pop(context, result)` 返回结果，轻点遮罩或滑动关闭时返回 null。
`Components.drawerStyleBuilder` 提供预设，实例的 `style` 优先。左右抽屉用
`Style.width`，上下抽屉用 `Style.height`，百分比以避开键盘和安全区后的空间为准。

## 抽屉和同轴 Scroll 的拖动交接

以底部抽屉为例，列表在顶部起手下拉时，三种模式都会拖动抽屉。区别在于不松手时能否交接：

| nestedScrollMode | 列表先滚到顶部，再继续下拉 | 抽屉完全展开后继续上推 |
| --- | --- | --- |
| `.locked`（默认） | 松手重拖 | 松手重拖 |
| `.continuous` | 接着拖抽屉 | 接着滚列表 |
| `.expandThenScroll` | 松手重拖 | 接着滚列表 |

例如，列表距顶部 20，手指下拉 50。只有双向连续模式会把剩余的 30 交给面板。
当抽屉向下偏移 40，手指上推 70，后两种模式会把多出的 30 交给正文，松手速度也由正文处理。

仅触摸拖动参与交接。滚轮和惯性越界不会拉出抽屉。取消手势时面板归位，不提交关闭。
