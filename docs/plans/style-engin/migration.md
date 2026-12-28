# StyleEngin 迁移记录

## 按旧计划找当前源码

[原计划](PLAN.md)、[审核稿](REVIEW.md)和[边界说明](contracts.md)引用的是规划时的目录和行号。排查当前行为时按下表查找，不要拿旧行号在新文件里下断点。

| 以前在找什么 | 现在从哪里读 |
|---|---|
| `cores/style/` 的独立引擎与 `cores/div/style/` 的组合逻辑 | 统一从 [div/style/index.dart](../../../packages/core_widgets/lib/src/cores/div/style/index.dart) 进入。[engin/](../../../packages/core_widgets/lib/src/cores/div/style/engin/README.md) 包含求值所需的声明缓存、字段读写、结果构造与变量快照；[Div 的订阅、动画和刷新](../../../packages/core_widgets/lib/src/cores/div/style/README.md) 在 `internal/`。环境和 `StyleContext` 留在索引旁。 |
| `div/style/cascade/resolver.dart` 的求值 | [StyleEngin.evaluate](../../../packages/core_widgets/lib/src/cores/div/style/engin/engin.dart)：原来的 `StyleResolver` 已删除。一次解析、实例更新和 Div 共用这一处。实例的输入、合批和通知在同文件的 `_commit`。 |
| `div/style/cascade/spec.dart` 的声明编译和变体顺序 | [StyleSpec](../../../packages/core_widgets/lib/src/cores/div/style/engin/spec.dart) 只存声明和缓存。[StyleVariants](../../../packages/core_widgets/lib/src/styles/style/variants.dart) 负责环境读取、状态规则和分支顺序。不要从 `CascadeTick.tick` 找解析，它收到的已经是目标。 |
| `div/style/internal/field_spec.dart` 的字段表 | [TransitionField](../../../packages/core_widgets/lib/src/styles/style/transition.dart) 声明继承和刷新标记，[字段操作](../../../packages/core_widgets/lib/src/cores/div/style/engin/field_spec.dart) 负责读写和插值。新增字段时还要更新稀疏声明提取。 |
| `div/theme_mode.dart`、`div/breakpoint.dart` | 对应[明暗](../../../packages/core_widgets/lib/src/cores/div/style/theme_mode.dart)和[断点](../../../packages/core_widgets/lib/src/cores/div/style/breakpoint.dart)作用域。环境是输入，布局参照不从这里取。 |
| `div/style/inheritance/propagator.dart` | [DamageRouter.route](../../../packages/core_widgets/lib/src/cores/div/style/internal/damage.dart) 合并一批变化，交给[子树遍历](../../../packages/core_widgets/lib/src/cores/div/style/internal/inheritance/subtree_walker.dart)。[RenderDiv.reresolveFromInheritance](../../../packages/core_widgets/lib/src/cores/div/render/div.dart) 决定子节点需要什么更新。 |
| `cores/event/` 下的实现和测试 | 目录改为 `cores/div/event/`。[入口](../../../packages/core_widgets/lib/src/cores/div/event/engin.dart)、[按压](../../../packages/core_widgets/lib/src/cores/div/event/tap/tap.dart)、[键盘](../../../packages/core_widgets/lib/src/cores/div/event/keyboard/keyboard.dart)；[独立派发](../../../packages/core_widgets/test/src/cores/div/event/dispatcher_public_api_test.dart)和[重入](../../../packages/core_widgets/test/src/cores/div/event/dispatch_reentrancy_test.dart)。目录名不表示必须先建 Div。 |
| `div/style/internal/benchmark_probe.dart` | [断言计数器](../../../packages/core_widgets/lib/src/foundation/benchmark_probe.dart) 供各模块写入，不从事件或渲染器反查。 |

实际跟一次调用看[从 48 × 8 开始的断点顺序](../../../packages/core_widgets/lib/src/cores/div/style/README.md)。如果要核对评审当时的实现，可在仓库根目录只读查看，不用切换分支：

```powershell
git show 7b31313:packages/core_widgets/lib/src/cores/div/style/cascade/resolver.dart
```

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
