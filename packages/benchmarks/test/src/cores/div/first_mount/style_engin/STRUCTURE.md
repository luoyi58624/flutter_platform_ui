# 100 个节点实际做了哪些工作

## 当前的组件路径

[矩阵](../matrix_test.dart)默认检查 17 个静态场景，另测普通 Widget 子树、手工渲染树和列表。每组先核对 100 个外框，再按实际 Div 查找节点；仅宽度、仅高度等场景的外层约束盒不冒充 DivElement。下表不含两边共有的 Wrap。

| 每批 100 行 | Flutter 元素 / 渲染对象 | Div 元素 / 渲染对象 | Div 主排版调用 | Div 完整效果扫描 |
| --- | ---: | ---: | ---: | ---: |
| 宽高 | 100 / 100 | 100 / 100 | 0 | 0 |
| 宽高和底色 | 200 / 200 | 100 / 100 | 0 | 0 |
| 单行文字 | 200 / 100 | 200 / 100 | 100 | 0 |

- 每个 Div 对应一个 DivElement 和一只 `_DivBox`，它就是 RenderDiv，没有额外的手工盒。节点目标、当前帧与盒快照在静态场景共享；没有时钟、时间线、派发器、焦点、状态源或变量读者时不为它们分配资源。
- 默认继承下的宽高和底色直接得到结果，`ResolvedStyleBuilder.build`、`BoxStyleBuffer` 和稀疏声明表均为 0。共享声明和逐行新建都按节点求值；矩阵中的 100 行带样式文字都要构建 100 次结果。盒子构造时记录约束修饰和绘制效果两组字段是否存在。`classify` 只统计完整扫描，不表示没有绘制矩形。
- 文字的另一层 Element 负责登记文字环境。布局与绘制复用一次输入。`textInputs` 是输入组装次数，`textPainterConfigureCount` 是写入参数的次数；[实际 layout 计数](../../../../../../../core_widgets/lib/src/cores/div/text/painter.dart) 在每一只主排版器内断言。换色不增加主排版调用，不能据此宣称系统完全不重建段落。
- `MOUNT_COUNTS=1` 导出的原始 E/R 含共有根，所以上表的 100 / 100 在日志是 101 / 101。所有结构遍历和断言均不进入文档页计时。

### 时间线与输入释放整理前后

`014b433e` → `9d8837e3`：相同 SDK，`MOUNT_MODE=shared`、`MOUNT_COUNTS=1`，矩阵的 42 条记录（含 Flutter 对照与列表分阶段计数）逐字段相同。额外检查 100 个 `Div(child: SizedBox(width: 42, height: 8))`，不计共同外框，两次均为 300 个 Element（Div、继承作用域、SizedBox 各 100）、200 个 RenderObject、100 次求值、100 次 Div 布局。无派发器、时间线、焦点或状态源。没有合并订阅，也没有用结构计数推算堆占用或耗时。

## 旧版节点归档

计数和计时分开。下表来自 [matrix_test](../matrix_test.dart) 开启断言的 Flutter 测试，不从 Profile 帧时长倒推操作数。[逐组归档](structure_instance.jsonl.gz) 使用运行时代码 `0d76aedf`，同时保留 Flutter 和 Div 的数据。表里 E/R 是本次子树的 Element / RenderObject 数，包含共有 Wrap 或列表，**不是只数业务 Widget**。其他列是 Div 的计数，构建指 `ResolvedStyleBuilder.build`；取缓存仍算进入了一次求值。

**`a4139e25` 复核：** 重新跑完三种声明模式，110 个键及已有计数与上面的归档逐项相同。另在测试中直接断言 `declarationListCount`：17 种静态场景 × 3 种模式的首挂均为 0。此断言不包括带按压反馈的列表，也不是从旧归档推算出来的。[正向用例](../../../../../../../core_widgets/test/src/cores/div/style/engin/spec_test.dart)再把同一声明用作变体，确认字段表确实会在需要时分配。

三轮各有 34 条批量记录和 8 条列表记录。列表记录逐项相同，合并后共 110 个不同键。与 [`0f58621c` 原始记录](structure.jsonl.gz) 对比，共有列只变了三格：显式空声明的结果构建次数从 1 / 100 / 100 降为 0 / 0 / 0。没有减少挂载或跳过布局。默认结构测试也检查空声明，不用设置环境变量。

| 输入 | Flutter E/R | Div E/R | 求值 | 构建（复用 / 等值 / 异值） | Div 布局 | 文字引擎 | 事件派发器 |
|---|---:|---:|---:|---:|---:|---:|---:|
| size | 101/101 | 101/101 | 100 | 1 / 100 / 100 | 100 | 0 | 0 |
| color | 201/201 | 101/101 | 100 | 1 / 100 / 100 | 100 | 0 | 0 |
| text | 201/101 | 201/101 | 100 | 1 / 100 / 100 | 100 | 100 | 0 |
| empty | 101/101 | 101/101 | 100 | 0 | 100 | 0 | 0 |
| emptyStyle | 101/101 | 101/101 | 100 | 0 | 100 | 0 | 0 |
| width | 201/201 | 201/201 | 100 | 1 / 100 / 100 | 100 | 0 | 0 |
| height | 201/201 | 201/201 | 100 | 1 / 100 / 100 | 100 | 0 | 0 |
| large | 101/101 | 101/101 | 100 | 1 / 100 / 100 | 100 | 0 | 0 |
| tight | 201/201 | 201/201 | 100 | 1 / 100 / 100 | 100 | 0 | 0 |
| fill | 201/201 | 201/201 | 100 | 1 / 100 / 100 | 100 | 0 | 0 |
| alpha | 201/201 | 201/201 | 100 | 1 / 100 / 100 | 100 | 0 | 0 |
| transparent | 201/201 | 101/101 | 100 | 1 / 100 / 100 | 100 | 0 | 0 |
| styled | 201/101 | 201/101 | 100 | 1 / 100 / 100 | 100 | 100 | 0 |
| han | 201/101 | 201/101 | 100 | 1 / 100 / 100 | 100 | 100 | 0 |
| mixed | 201/101 | 201/101 | 100 | 1 / 100 / 100 | 100 | 100 | 0 |
| rich | 101/101 | 201/101 | 100 | 1 / 100 / 100 | 100 | 100 | 0 |
| label | 501/401 | 201/101 | 100 | 1 / 100 / 100 | 100 | 100 | 0 |
| list mount | 160/83 | 110/43 | 10 | 10 | 10 | 10 | 10 |
| list scroll | 160/83 | 110/43 | 20 | 20 | 20 | 20 | 20 |
| list down | 160/83 | 110/43 | 21 | 21 | 20 | 20 | 20 |
| list up | 160/83 | 110/43 | 22 | 22 | 20 | 20 | 20 |

- 普通盒、文字和组合色块各 100 个新节点。没有事件派发器、状态读者、变量源、焦点、动画驱动或重型绘制控制器。宽高加背景只需官方一半左右的渲染节点；纯文字和官方 Text 的 E/R 数相同。**节点少不等于耗时少。**
- list 的 E/R 是各阶段**仍在树上**的数量。其余列是从本次首屏开始**累计**，绝不能把 scroll 的 20 当成又挂了 20 行。首屏和滚入分别只建 10 行，按下与释放各只增加一次样式求值，不新增 Div 布局、文字引擎或事件派发器。
- 空声明用例也走了不同调用位置的覆盖；没有字段可变时“异值”只是另一遍等值检查，不把它写成异值的性能结论。手工代理盒的宽高与背景组另验 100 次真实布局，0 次目标求值、0 个事件派发器和时钟。
- [等价性](../equivalence_test.dart) 另对固定字体下的行框、基线、命中、语义文本和像素做比较，包括列表滚入和按下、释放。它使用小样检查画面，不把拍图的成本混进计时。

## 文字：配置次数不等于排版次数

本节是 `0f58621c` 的框架侧核对，未将这些附加列移植到新版记录。先用原 SDK 对同一份代码跑矩阵，再用**临时 Flutter 框架副本**从框架侧计数。归档合并前核对两次共享字段，三种声明模式总共 110 个不同键完全相同（列表各次相同只保留一份）。不修改安装目录、运行时代码或正式采样二进制。

| 位置 | TextPainter.layout 调用 Flutter / Div | 创建正文段落 Flutter / Div | 正文 Paragraph.layout 调用 Flutter / Div |
|---|---:|---:|---:|
| 非文字盒 | 0 / 0 | 0 / 0 | 0 / 0 |
| text、styled、han、mixed、rich、label，分别各 100 个 | 200 / 100 | 100 / 100 | 100 / 100 |
| list 首屏 | 20 / 10 | 10 / 10 | 10 / 10 |
| list 滚入 | 40 / 20 | 20 / 20 | 20 / 20 |
| list 按下 | 41 / 20 | 20 / 20 | 20 / 20 |
| list 释放 | 42 / 20 | 20 / 20 | 20 / 20 |

三种声明模式的计数一致。100 行文字时，两端都只有 **100 次正文段落构建和 100 次底层段落布局调用**。Flutter 多进入 100 次 TextPainter.layout，不代表多做了一次段落排版。按压与释放时同理。这里量的是 Dart 到段落接口的调用数，不是字体引擎内部缓存未命中次数、字形整形次数或速度。

### 核对计数的做法

在隔离副本的 `.dart_tool/package_config.json` 中，仅将 flutter 的 `rootUri` 切到复制出的 Flutter 3.50.3（`493b58a7f9`）框架包，清空该副本的旧编译缓存或重编译 kernel。保持 `--no-pub`，不要刷新掉路径。只在框架副本的 `lib/src/painting/text_painter.dart` 中加静态计数，在矩阵每处 `BenchmarkProbe.reset()` 同时清零，`count` 时读取，增量如下（行号是插入前的版本）：

| 归档键 | 增量位置 |
|---|---|
| calls | 1270，TextPainter.layout 方法入口，含提前返回的情形 |
| buildP | 1250，_createParagraph，构建正文段落 |
| firstPass | 1313，布局输入宽度确定后第一次调用 Paragraph.layout |
| secondPass | 1325，因宽度调整再次调用 Paragraph.layout |
| paintPass | 1396，绘制时重新建段落并布局 |
| templates | 1152，行高模板，另计不混入正文 |
| configured | 已有的 BenchmarkProbe.textPainterConfigureCount，只检查 Div，不代表 Flutter 没有配置 |

以上所有组 `secondPass`、`paintPass` 和 `templates` 均为 0。`structure.jsonl.gz` 用 gzip 解开后每行是一个 JSON 对象，唯一键为 case、mode、phase、arm。框架侧计数只用于本次核对；平时运行下方测试无需替换包，默认只输出结构列。

## 复跑结构断言

在 `packages/benchmarks` 运行。各模式使用单独的测试进程。

```powershell
$env:MOUNT_MATRIX = 'size,color,text,empty,emptyStyle,width,height,large,tight,fill,alpha,transparent,styled,han,mixed,rich,label'
$env:MOUNT_COUNTS = '1'
foreach ($mode in 'shared','equal','vary') {
    $env:MOUNT_MODE = $mode
    flutter test --no-pub test/src/cores/div/first_mount/matrix_test.dart
    if ($LASTEXITCODE) { throw "结构不符：$mode" }
}
```
