# StyleEngin 迁移记录

## 完整快照的比较

`ResolvedStyle` 现在描述**同一节点的完整输出**。原来只有 `pixelSnap` 不同的两个结果比较相等，应用端若据此早退会漏掉绘制。现在五项本地值参与 `==`、`hashCode` 和生成的 `copyWith`：

| 读取 | 作用范围 |
| --- | --- |
| `options` | 本盒的像素对齐、物理绘制单位等选项。像素对齐只需重绘，不触发布局。 |
| `textOptions` | 本段文字的基线、行高分布、缩放、语言和排版配置。 |
| `userSelect` | 本层选择声明，参与者按原选择边界寻找最近的显式值。 |
| `selectionColor`、`selectionBackgroundColor` | 本层选区贡献。仅激活分支按深度优先逐槽覆盖；缺项向祖先回退，与正文按层级联及组件选中态互不替代。 |

- 对同一盒子做快照缓存、集合去重或跳过更新，仍用完整相等。只判断后代继承是否变化，用 `old.inheritedValuesDiffer(next)`，不要用完整相等替代。这里只比较可继承的文本外观、段落对齐、继承盒组和变量表；选区贡献沿独立路径通知。
- 这些值放在一个可空的 `local` 槽中，无配置时不创建对象。直接读取上述五个 getter 即可。构造手工结果时可传 `local: ResolvedStyle.localValues(options: const .new(pixelSnap: true))`；使用 `value.copyWith(local: null)` 清空整组，未传时保留。已有快照上的动画和变量补丁保留本地组，构造子节点时不借用父级本地组。
- `effectiveTextStyle()` 默认使用本地文字选项。原有显式传入选项的入口仍可用。配置校验不变：局部选项不能藏在未激活变体、选区、入场或关键帧内。
- 库内未以完整结果为键维护跨树缓存。字段差异、文本缓存和变量按键订阅不以完整结果是否相等代替自身的判定；第一次提交也不能靠结果恰好等于默认值来猜。

对应断言见 [options_test.dart](../../../packages/core_widgets/test/src/cores/div/style/options_test.dart) 和 [pixel_snap_test.dart](../../../packages/core_widgets/test/src/cores/div/render/pixel_snap_test.dart)。
