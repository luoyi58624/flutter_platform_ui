# 三种滚动布局：实施记录

对应 [VIEWPORT.md](VIEWPORT.md)，实现针对 `8dedb57e` 的滚动代码；隔离验收用 `21a99507` 加本轮迁移目录前的 29 个文件。其余会话的工作树、依赖锁和审计报告均未纳入。Flutter 3.50.3 / Dart 3.14.3，Windows 无头测试。

## V1–V4：布局与尺寸

| 入口 | 必填 | 布局特有参数 | 挂载方式 |
| --- | --- | --- | --- |
| `Scroll` | `List<Widget> children` | padding、spacing、paintOrder、scrollCacheExtent、adjust | 空、单项、普通和懒段混排共用一个混排视口 |
| `Scroll.single` | `Widget child` | padding | 一个普通盒子，不创建段索引，不接收懒段 |
| `Scroll.viewport` | `Widget Function(BuildContext context, ScrollState state) viewportBuilder` | 由正文自己决定内部几何 | 给普通 Widget 树提供输入、刷新、裁剪和显露边界，不重复平移 |

三个都是 const 构造，共用同一份 ScrollState、轴配置、物理、外部 builder、轨道、刷新、主滚动区、键盘、焦点、命中、语义和恢复。默认与单盒的 padding 随内容滚走，builder 放的是不随正文滚动的装饰。只有默认布局接受本层行命令。不新增导出类型，也不恢复 ScrollDriver、tableViewport。旧计划 P1–P5 的独立破坏性迁移不在本次范围。

[自定义视口](../../docs/scroll/viewport.md)通过 `bool applyDimensions({required Size viewportSize, required Size contentSize, Offset correction = .zero})` 提交有限尺寸和一次增量。先按校正前的位置判定是否贴尾，更新所有启用轴后比较最终 XY。依赖窗口的布局在返回 false 时按最新 getter 重选，不重复加增量。刷新运动由 State 持有，已计入像素的间隙随内部轴保留。混排、单盒及自定义布局不靠 GlobalKey 移接刷新器。

**边界**：使用正文根作为唯一尺寸提交者。切换构造或更换根时保留候选偏移，但使旧运动和行程失效。直接根之外的 RepaintBoundary 代理可独立重排，挂载检查只跟随已有帧、不请求连续刷新。调试模式可校验 Flutter 当前布局对象；发布模式可检查挂载、根和帧阶段，但不能从尺寸反推出任意深层调用者。不要在 build、paint 或异步回调里写入；自定义复合容器更换深层提交者时同步更换根 Key。

目录以 [viewports](../../../packages/core_widgets/lib/src/cores/scroll/viewports/) 为准。公共库入口保留在 scroll/viewport.dart，内部单盒在 viewports/single/viewport.dart，混排、列表和网格在 viewports/virtual/，共用边界和自定义边界分别为 viewports/base.dart、viewports/custom.dart。原 box 和 virtual 实现不保留副本。PageView、编辑器、选区、基准和白盒测试均切换内部引用，测试随源码归入 test/src/cores/scroll/viewports/，公开导入不变。

## V5：表格

表格的 builder 保留表头、固定行、合计与正文轨道；正文自己按父级剩余空间选行列，通过同一 State 提交列总宽和行高索引。删除 grid.limit、伪装成默认单项的 children 和抵消外层投影的横移。冻结带显露算法留在表格，以 SDK RenderAbstractViewport 接入两轴，不在滚动内核引用表格。定高时只挂载可见中列和固定列；自动行高必须测量整行。

## V0、V6：对照与复现

- 修改前分五批：state + padding 17、axis_window + index_regression 24、PageView 56、表格 14、绑定与编辑身份 4，计 115 条通过。旧绑定用例要求默认 children 非空，迁移后改查真实已布局窗口、同一 State、没有混排祖先；原排序、拖动、行高与命中断言保留。
- 自定义窗口 300×500、内容 800×1800，最大位置 (500,1300)，最短显露至 (160,260) 后实际命中；内容缩短时 (420,1100) 同帧夹断至 (50,150)。单盒 600×1000、四边 10 的行程为 (320,520)。覆盖外部留白、双向滑块、锁轴/自由拖动、滚轮、键盘、反向、RTL、嵌套、拖选、焦点、语义、刷新和恢复。
- 补测实证：贴尾误判 1500 → 1310；刷新换构造重复补偿 180 → 120；代理内卸载后不再保留旧尺寸；表格由行 900 回行 100 首次测出三行变高时 4240 → 4000。原重复绑定刷新器的错误类型也已恢复。修正后自定义视口 18 条、表格主体 18 条、刷新 15 条、视口交互 24 条通过。
- 复测入口：在 packages/core_widgets 下按文件执行 `flutter test --no-pub --concurrency=1 test/src/cores/scroll/viewports/custom_test.dart`。同目录另有 single/viewport_test.dart、interaction_test.dart、work_test.dart 及 virtual/；表格在 test/src/base_widgets/data/table 和相邻的 table_identity_test.dart。每个子集限时 10 秒，记录并复查进程身份。
- [独立审计](AUDIT_8dedb57e.md)中的历史边界问题不因本次回归通过而自动关闭。

## V7：工作量

320×240 窗口、同一 320×2400 正文，预热后 32 次移动。默认单项视口子树 4 个 Element、3 个 RenderObject；单盒为 3、2。两者均无新增正文构建、创建或布局。未外加重绘边界时默认正文重绘 0 次，单盒 32 次；正文包 RepaintBoundary 后均为 0。单盒省去段节点，不代表所有场景都更快。

10000 行、102 列、320×200 正文，移 3px 时业务单元格无新建、重排或重绘；跨一行创建及释放各 5 个。16 次远跳后峰值 6 行、30 个存活单元格，累计创建 515、释放 485，移除表格后归零。计数是保留对象上界，不是 RSS、堆快照或设备帧率。

## 全量验收

在各工程执行 `flutter test --no-pub`；用例数不叠加复跑。耗时含工具启动，多个工程可同时运行。

| 隔离工程 | 通过 | 失败 | 秒 |
| --- | ---: | ---: | ---: |
| packages/core_widgets | 3882 | 0 | 296.28 |
| packages/win_ui | 355 | 1 | 151.17 |
| packages/win_ui/example | 418 | 0 | 298.36 |
| packages/material2_ui | 480 | 0 | 212.50 |
| packages/material2_ui/example | 128 | 0 | 100.03 |
| docs | 64 | 1 | 69.28 |
| example | 96 | 0 | 103.63 |
| 合计 | 5423 | 2 | — |

- 两项历史失败：docs 的 widget_boundary_test 检查到示例 IDE 的 chrome.dart 指定 Consolas；win_ui 的 example_imports_test 仍缺 WinLabels。未修改其预期。工作区并行的按钮页还导致示例 4 条和 docs 导入检查 1 条失败，隔离后均消失。
- 隔离根目录 analyze 无诊断。切到最终目录后，63 个相关 Dart 文件的 analyze、格式检查均通过；Dart 文件剔除导入、导出和 part 指令后与隔离副本一致。预览索引仅新增 scrollBoard，`dart run tool/previews.dart --check` 验证 165 项。
- 目录调整中一次单盒测试在加载阶段触及子集上限（9.91 秒），仅结束已核实身份的本批进程，复查无残留。未放宽限制；错开全量，用 `--no-test-assets` 复测不依赖资源的目录检查、单盒及内部模式，分别 4.24、4.00、5.30 秒，均通过。
- 移动源码后 imports_test 发现测试目录未同步；按源码目录迁移测试，保留检查规则。最终路径重新运行常规核心全量（含资源）：3882 条通过，230.83 秒；另在 packages/benchmarks 串行运行：47 条通过，63.86 秒。
