# 成品组件复查：从静态页面到操作状态

工作区 `flutter_platform_ui_material2` / `feat/material2`。本轮从 `84d24a9` 开始。原工作区是另一个会话的 event，含未提交改动，不要切换、暂存或回写。先看 [分层审计](material2-base-audit.md)。用户已指出：迁移通过不等于设计或交互达标。不要把测试总数作为完成判断。

## 当前进展

此分支跟进了 event 已提交至 `ed182c7` 的版本（`ec4ac9f`），不读取主工作区未提交的事件代码。本轮的核心改动在基础组件，不另写手势引擎。应用依赖单一品牌入口；平台协议、模型和样式可以公开，基础控件构造器仍由品牌包内部消费。

| 领域 | 复现、修复和可复核结果 |
| --- | --- |
| 波纹、开关 | 顶栏的直径 64 被内部 48 的 Stack 切成方块；`2189622` 修复裁剪归属。列表中改为跟随滑块中心；悬停、按住、动画中途、取消和禁用分帧测。双指加入必须撤销预览，两种松手顺序及后续单击均测。32/20 宽下实测行程 12/4，正常为 24；仅开始横拖时测量。外部同值重置、换绑均使旧异步确认失效，减少动画时等待 1 秒不持续排帧。 |
| 表格 | 旧版 48 列扣 2×16 留白，连 18 标记也容不下。控件列独立布局，40 热区、混合选择语义留在基础层，图形和排序图标留在品牌。项目成员演示保留选中、排序、编辑、取消；窄屏将次要字段/编辑移入详情。|
| 树和图标 | 去掉文本箭头回退与固定 240 高的示例占位。按实际可见行确定高度、选择变更只刷新相关行；5,000 节点、方向键和禁用项、RTL、组字节点移动分别验证。图标接入最近子树预设，区分未注入与显式关闭。|
| 单选、多选 | 128 项组变化只通知受影响选项，约束边界变化仍需刷新可用状态。测试同帧拒绝、重复值、半选、只读及同值重置。极窄布局只缩小标记，标签换行仍属于同一命中区域。 |
| 表单 | 不重建编辑器。重置同值也撤销输入草稿，用户修正后只复验已有错误的字段；长错误随内容增高。金额 1.005 舍入，选择器区分搜索与已提交值，组字期间收起面板不反弹，集合型选项不拆开。 |
| 输入布局 | 无前缀输入框在微软雅黑 1.15×、RTL 下光标偏高 9.8，带前缀偏高 1.8。单行内容方向居中，实际初始/聚焦/输入后三帧偏差均降至 0。仅对齐仍会导致无固定高度的日期选择器吞满 600 高：单行再以 heightFactor 约束，回归 44 和大字 68 两档。 |
| 日期、时间和滚轮 | `M2Components.localizationsDelegates` 提供与日历实际类型匹配的语言委托。跨年选日、RTL 大字及时间双表盘实拍；修复滚动中选中项保持、窄屏长标题、禁用时间刻度。最近可用时间按有序刻度定位，不再逐分钟扫一整天。 |
| 进度和滑块 | 4 高轨道不能裁掉 26 高读数。窄屏、大字、减少动画，传输暂停恢复及页签草稿切换已有交互测试。绝对滑块首个越阈值位移只有 DragStart，旧版只收到一次 move 就松手会丢掉整段位移；`1ebd55b` 在胜出帧定位，相对模式仍按后续增量。播客选段仅联动局部读数，测鼠标第一帧、RTL 触摸和键盘。 |
| 按钮 | 画廊自定义主色遮住了包内默认暗色描边、文本按钮对比度低至 2.37 的问题。自动取可读色，显式前景/图标/底色优先；两套亮度、两种表面、六种语义色、四种变体和悬停组合测试 4.5 阈值。按钮示例支持取消等待、重复点按防重和本地名额回滚。 |
| 菜单与导航 | 右键与普通菜单共用品牌菜单行，窄屏回收空快捷键栏；选择靠后页面时目录滚至当前项。Windows 7/10 列表区分按下和选中。320 宽三级菜单原会盖住父项，改成带返回首行的原位子菜单；足宽仍级联。数据菜单的 Esc 由菜单焦点域先逐级处理，自定义 builder 保留原策略。 |

## 检查方法

- 优先给已有基础组件补行为和可定制边界；状态、焦点、滚动、语义只保留一个事实来源，品牌负责配色、尺寸、图标和反馈。不增加全局注册表，不向应用导出裸组件。
- 对照旧版和修复版的同尺寸实拍。当前本地旧 Debug 窗口可能仍在运行，以 **实际编译来源** 判断是否修复，不结束用户进程。验收需要桌面浅色、窄屏暗色、大字和 RTL；交互组件还要检查中间帧。示例不许单独画替代控件来掩盖默认外观。
- 每批先跑目标测试，测试子集用独立进程和 10 秒限时；跨层修改再跑包级全量与静态分析。截图脚本说明见 [画廊](../../../packages/material2_ui/example/README.md)。每批在此写下真实结果和未解决项，不要把计划当成已交付结果。

## 2026-12-26 22:10 本地检查点（至 `1e5b804`）

- 最终包级 `flutter test --no-pub --no-test-assets -r expanded`：core_widgets 3,463，material2_ui 318，material2_ui/example 60，win_ui 24，win_ui/example 7，合计 3,872 通过。五处 `dart analyze` 均无诊断。包级全量不计入 10 秒子集；子集采用先预编译、再按文件或页面分组启动 Flutter 测试引擎，测试超时不能当成功。不要把多份自定义 binding 塞入同一个进程，也不要拿旧内核测新代码。
- 真实字体覆盖 32 个 M2 示例的桌面、深色窄屏 RTL、320×760 1.5 倍大字三档。连同操作帧 M2 129 张、Win 15 张。代表图见 [Material 2](../../../packages/material2_ui/example/README.md)、[Windows](../../../packages/win_ui/example/README.md)。本地 `packages/material2_ui/example/build/m2-ui-acceptance-20261226.zip` 是这些帧的归档，不纳入 git，摄于最后的侧栏跨断点修正之前。
- Web Release 复查发现手动翻到下方的目录在跨断点后回到当前页，同样会清空搜索。红测试中 1,222→463；仅保活隐藏列表还会变成 1,018。最终在桌面列表卸载时只保留数据，复测 1,222→1,222。[回归](../../../packages/material2_ui/example/test/navigation_test.dart)覆盖滚动、查询与点击目标。
- 重新构建后，在浏览器中全选跳过只读成员（5/6），搜索 tree，1280×720 → 360×800 → 桌面后还能打开筛选到的树，已有选择未丢；单击折叠后树高度收缩、路径保留。此前还在浏览器中查看开关悬停、拖动、切换以及禁用子项。首次显示不常用汉字时看到短暂方框，字体加载后消失；未知离线首屏体验。
- M2 的 Windows Release、Web Release 和 Win 的 Windows Release 已构建。旧 Debug 进程未替换。主工作区 event 此时已含 `fcbb0be` 且仍有并行改动，以上测试以功能分支内的 event 版本为准，未反向合并或推送。

## 2026-12-26 22:39 本地检查点（实现至 `71322dc`）

- **单选与弹窗**：基础单选组有一个 Tab 入口，进入已选或首个可用项。方向键按当前布局循环，跳过禁用和不可遍历节点，不改调用方节点的属性。M2 共用选择热区，焦点环和文字留空；[城市对话框](../../../packages/material2_ui/example/screenshots/m2-dialog-radio-focus.png)改成整行一个语义和点击目标，方向键先改草稿，完成才交付。第一次真字体出图发现 RTL 标记距右边 148，补根样式方向后实测 0。另见[跨行键盘预览](../../../packages/material2_ui/example/screenshots/m2-radio-focus.png)。
- **按钮组**：非铺满型按钮组在窄栏压缩过宽选项；撤掉选项再补回不得抢走其他控件的焦点。集合本身也能当多选项的值。M2 只处理外观与悬停；[邀请函](../../../packages/material2_ui/example/screenshots/m2-button_group-large.png)可用键盘调对齐、多选叠加样式和设置字号上下限。
- **静态通过不代表点击时正确**：直接挂载 loading 的像素测试通过，但真实点击报名后 400ms，尚未消退的黑色波纹把暗色进度环压到 2.49:1。默认禁用底就位、余波移到前景下方后，同一帧为 4.04:1，亮色 2.45→3.98。40–560ms 多帧采样最低暗 3.23、亮 3.70。保留自定义颜色。[实际点击回归](../../../packages/material2_ui/test/button_contrast_test.dart)和[画廊帧](../../../packages/material2_ui/example/screenshots/m2-button-wait-large.png)。
- **表单**：默认暗色错误字在画廊卡面上对比度 3.85→4.95，半透明卡面 2.92→4.77，填充框边线 2.46→4.02。长错误消息不侵入下一项。RTL 页面显式指定邮箱段落方向和靠右对齐，草稿显示 `xiaolin@`，而非 `@xiaolin`；验证了 Flutter 测试输入通道的方向配置。
- **弹层**：有焦点的 Tooltip 目标位于对话框或抽屉内，或自定义 PopupMenu 内再开 Dropdown，首个 Esc 原会退出两层。现在仅已打开且命中 Esc 的 Popup 消费事件；模态内容在子项处理后挡住裸 Esc 连发，下一次按下仍可关闭。验证自动聚焦、Tab 闭环、修饰键、关闭还焦、无子项弹层叠放。局部焦点域不复刻自定义 Navigator 的逃逸策略；仅悬停、焦点在外的 Tooltip 不抢按键。
- **验证**：包级全量 core_widgets 3,470、material2_ui 332、material2_ui/example 66、win_ui 24、win_ui/example 7，合计 3,899 全部通过。之后仅把测试节点清理改为逐个登记，重跑两组单选 8+7 通过；五处 `dart analyze` 无诊断。测试文件有自定义 Binding 时必须独立进程运行。最新 7 页 × 3 档及 4 张交互帧，加 8 张对比帧，存于本机 `packages/material2_ui/example/build/m2-ui-acceptance-71322dc.zip`，不覆盖上一批 144 张。
- **运行版本**：本次发现旧 Debug 和默认 Release 均在运行，均未关闭或替换。使用同一 Flutter 生成配置，在独立 CMake 目录构建安装了 M2 Windows Release：`packages/material2_ui/example/build/windows-71322dc/x64/runner/Release/m2_example.exe`（本机产物，不进 git）。M2 Web 和 Win 示例 Windows Release 已重建。新包构建与固定帧验证并非原生系统操作复测；勿把旧窗口和新成果混淆。

## 2026-12-26 23:08 本地检查点（实现至 `40b35e0`）

- **通知生命周期**：同帧插入 16 条再销毁 Overlay，原来只结束 15 个等待；业务页 dispose 时关闭提示会在锁树期标脏；已退场 80ms 的撤销按钮仍能用 Enter 再提交。基础 Notice 处理了首次挂载前销毁、被不透明层盖住、页面主动关闭和退场中的焦点/语义隔离。见[基础回归](../../../packages/core_widgets/test/src/base_widgets/overlays/notice_test.dart)。
- **通知外观**：320×760 RTL 大字下，原轻提示下边界 760，归档消息从 688 开始，重叠挡住撤销。现按所属 Overlay 登记实际消息高度，替换时取仍可见的较高者，与底栏和 IME 共用基线。键盘升起首帧原为 290，改后首帧和静止时均 354。默认语义消息有 8 种明暗组合低于 4.5:1（浅色警告仅 2.16:1），改按合成亮度选择前景后全部通过。保留显式颜色。见[共存实拍](../../../packages/material2_ui/example/screenshots/m2-archive-toast-large.png)、[离页和替换](../../../packages/material2_ui/example/test/feedback_example_test.dart)。
- **Tooltip**：鼠标在提示内按住拖出松开，或长按后移入不带 hover 触发的提示，旧计时可能被永久取消。现按触发方式和松手位置恢复退场。默认横向文字用实际可用宽度测量，两侧都不够三字时换轴（短文本按自身长度），不改普通菜单、自定义壳或固定宽度行为。320 宽的按钮原被压住 16，修复后间距 8；180 宽切到上下方。暗色默认提示不露出后方图标，半透明自定义底原 3.63:1 的对比度现也达标。[共享权限、长按与鼠标接管](../../../packages/material2_ui/example/test/tooltip_example_test.dart)。
- **编辑手柄**：此前“短暂遮挡”的假设不成立。Android 行为模拟静置 60s 后仍挡住 32 个错误字形像素。直接缩小尺寸会使热区中心上移，点击相邻字符失败。最终 M2 只绕尖端缩小绘制，保留原锚点和 44×44 热区；常规/紧凑、1.5× 和 2× 取样无字形遮挡，保留 iOS 选区杆及调用者手柄。普通点击 4→5、拖动 7→5、触摸边缘 5→3、选词 4..11→4..8。[组件回归](../../../packages/material2_ui/test/selection_handle_test.dart)。
- **Win 菜单**：RTL 宽屏 140+4 的下级菜单位移由 +144 改成 -144，键盘按阅读方向展开和返回；近边缘按实际余量翻转。Win7/Win10 三级右键菜单转入 Alt+F 只留一个菜单，两次 Esc 后回到原文件；另测 F10 接管下拉和 Alt 后助记键只执行一次。[资源管理器](../../../packages/win_ui/example/README.md)。
- **验证**：全量 core_widgets 3,478、material2_ui 347、material2_ui/example 70、win_ui 27、win_ui/example 9，合计 3,931 全部通过。五处 `dart analyze` 无诊断。12 个页面各 3 档 + 4 张交互帧，另含 Win、手柄、提示和修复前对照，本机 `packages/material2_ui/example/build/m2-ui-acceptance-40b35e0.zip` 共 73 张。原 Debug 与默认 Release 均在运行，未关闭或覆盖；新版 M2 Windows Release 在 `packages/material2_ui/example/build/windows-nightly/x64/runner/Release/m2_example.exe`，71322dc 副本保留。M2 Web 和 Win Windows Release 也已构建。产物未纳入版本库。

## 2026-12-26 23:39 本地检查点（实现至 `6d7f99b`）

- **标签**：删除区最上方 1px 原会误点标签主体；键盘删除首项会把焦点丢到页面。基础层按值订阅、防同帧重复操作；删除后只在同组接续，尊重主动移焦和数量下限。M2 分开 48 热区和 32 圆形反馈；测试零间距、RTL、选中与禁用。原 48 种组合有 20 种文字不达 4.5:1，补上选态后复核 96 种。示例改用[江南周末游](../../../packages/material2_ui/example/screenshots/m2-tag-wide.png)实测两组联动、[无匹配结果](../../../packages/material2_ui/example/screenshots/m2-tag-filtered-rtl.png)和重置。
- **日期和时间**：[年份、日与表盘回归](../../../packages/material2_ui/test/picker_surface_test.dart)覆盖暗色、极亮和半透明主色。默认暗色指针与盘面 1.67→3.07:1；半透标题 2.26→9.31:1。时分秒指示不只靠颜色，表盘与加减键可预览、移出和取消。年视图区分禁用/选中，240 宽 2× 仅在格内收紧数字。[320 宽 RTL 大字的跨年与时分实拍](../../../packages/material2_ui/example/README.md)已更新。
- **Tooltip**：ListView 的缓存节点滚出后仍能点到提示；KeepAlive 的非有限锚点会把提示移到窗口右下角。现在用既有定位回调检查祖先裁剪，完全离开时保留状态但停止显示、命中和聚焦，露回 1px 同帧恢复；不影响普通菜单。实测无裁剪、外套 ClipRect、嵌套缩放及键盘焦点，见[裁剪回归](../../../packages/core_widgets/test/src/base_widgets/overlays/tooltip_clip_test.dart)。单独原地切换祖先 clipBehavior、不触发布局或锚点变化时，须待下次定位才重算；没有全局逐帧监听。

### 万行 Release 对照

[独立入口](../../../packages/material2_ui/example/tool/large_data.dart)和[复现方法](../../../packages/material2_ui/example/README.md)。Windows x64，Flutter 3.50.3 / Dart 3.14.3，Impeller，隐藏宿主加载本地 Release 引擎和 AOT。900×600 视图，表为五列，树为同层带图标叶子，均为 10,000 项。优化前后分别编译、交替启动，每种 5 进程，每个阶段 60 帧，共 3,600 帧。初版直接关联 frameNumber 会错位，改以 Timeline.now 匹配引擎构建起止后，20 份 CSV 各 180 个不同帧号、无缺项。末帧均从 2943 开始，除 6px 宽滚动条淡出外内容像素相同。以下为 build 中位数 / P95，单位 ms；不是事件分发耗时，也不把 build 和 raster 相加。

| 每帧命令 | 表：原 → 新 | 树：原 → 新 |
| --- | --- | --- |
| 逐行滚动 | 0.880 / 1.311 → 0.892 / 1.226 | 0.543 / 1.282 → 0.527 / 0.950 |
| 切换选择 | 1.593 / 2.450 → 1.366 / 2.164 | 0.494 / 0.864 → 0.527 / 0.943 |
| 跨区跳转 | 4.107 / 6.444 → 4.174 / 5.387 | 3.476 / 4.741 → 3.584 / 5.667 |

- [表头三态](../../../packages/core_widgets/test/src/base_widgets/data/table/table_test.dart)：相同稀疏替换序列的条件调用 40,001→5。保留全选、锁定、跨页、重复键和通知顺序。整体赋值命令中位 8→13µs，省下的是随后重算全页的成本，非赋值本身。选择阶段也有单帧 11.057ms，不能当作稳定帧率承诺。
- [树叶](../../../packages/core_widgets/test/src/base_widgets/data/tree/tree_test.dart)：固定占位省一个 Div，默认标签省一个 Builder；自定义边距与双向对齐保留。逐行 P95 降低，但选择和跨区跳转本轮反而稍慢，**不能声称树整体提速**。进程峰值 RSS 中位（MiB）表 124.5→123.2、树 113.3→113.3；结束时表 107.8→113.0、树 105.6→110.0。跨进程指标不能用来判断泄漏。
- **验证与产物**：首次 core 全量查出新测试直接导入 Flutter widgets，改为基础入口和显式别名，重跑入口 15、裁剪 6 和全量。core_widgets 3,489、material2_ui 359、material2_ui/example 72、win_ui 27、win_ui/example 9，共 3,956 通过，五处静态分析无诊断。示例下 `build/m2-ui-acceptance-6d7f99b.zip` 包含 216 张图和 20 份 CSV（measure 为原、optimized 为新），已查完整性。Windows 新版 `build/windows-nightly/x64/runner/Release/m2_example.exe`，应用数据已重新编译安装，没有覆盖运行中的默认 Debug / Release。另生成 Web Release `build/web-nightly-local`；仅验到 useLocalCanvasKit=true、wasm 和 JS 落盘，**未验断网首屏**。产物均不进仓库。

## 2026-12-27 00:11 本地检查点（实现至 `7ea2db5`）

- **树**：240 宽窗口右界 x=520，修前 LTR 按 End 标签右界 840，RTL 首行右界 820；暗色切换还会把离屏宽度 92 清成 0。基础树按阅读方向平移、命中和拖动，键盘先定位纵轴、测完真实前缀再横移，Home 回到起点。双轴编辑器仍按物理方向滚动。第一轮布局断言通过，实拍却发现 RTL 文件名穿过图标，原因是行的省略配置未传到标签盒。补上标签排版、M2 选中和按压对比后，[十二级目录](../../../packages/material2_ui/example/screenshots/m2-tree-end-rtl.png)和[图标间隙逐像素断言](../../../packages/material2_ui/example/test/tree_navigation_test.dart)均通过。
- **万行目录**：控制器复用行、父节点与当前槽位，不再给每次展开重建全量下标表，折叠后旧槽位不能冒认新行。按示例 README 的 folders 入口，Windows 隐藏 Release 宿主交错 5 对进程，各 300 帧，全部配对。每进程四遍相同远跳再开合目录 60 次，开合 build 中位/P95 5.332/10.299→4.232/7.139ms，五对中位均降低。远跳并未整体变快：第一遍 4.380/7.153→4.631/8.280，第四遍 4.559/6.542→4.549/7.412。新版本四轮末 RSS 中位 115.2、110.2、118.1、117.8 MiB，不支持单调增长结论，也不能排除不同路径的长期增长。末帧差异仅滚动条。
- **面板与控件**：抽屉保留打开处 RTL，不交换物理停靠方向；面板按页面、遮罩、填色合成，正文 1.98→4.72，反向浅遮罩 2.48→4.70。键盘挤压时长标题与正文一起滚动。普通文字按钮按住浅/暗 4.36/3.65→6.14/5.06。顶栏 #999 标题 2.85→7.37，主色图标同色底 1→5.16；抽屉和顶栏系统图标对照 Android/iOS。菜单分支、独立行底、禁用快捷键和图标按压分层，320 RTL 与 40 项键盘跳过禁用实拍。显式覆盖、照片和渐变背景不承诺自动适配。
- **验证**：core_widgets 3,496、material2_ui 375、material2_ui/example 74、win_ui 27、win_ui/example 9，合计 3,981 通过；五处静态分析无诊断。一次菜单聚合组超时，核实终止、拆组复验且全量通过。手动 tester 需带 --use-test-fonts，缺少时编辑器选区前置条件失真。示例 build/m2-ui-acceptance-7ea2db5.zip 已核验 274 图、10 份 CSV；windows-nightly 的 Release 应用数据已更新，默认两个运行窗口未覆盖。

## 2026-12-27 00:40 本地检查点（实现至 `22ce276`）

### 搜索、组字与弹层

- **误选**：320×760 确认框下方键盘占 350，原候选面板 y=8..328 完全遮住输入框 y=184..228，点清空会选中第六项。[修正前](../../../packages/material2_ui/example/screenshots/m2-select-ime-before.png) → [修正后](../../../packages/material2_ui/example/screenshots/m2-select-ime-after.png)。基础 Popup 只在调用方明确需要滚动时按锚点两侧的可用高度测量；Select 视口变化后重新显露高亮项，原第 30 项从不可见变为 y=128.5..176.5。主动清空和点选撤回临时组字，普通开合和外部改值不主动打断输入法。
- **转焦**：在 RTL 中选「杭州创意园 A 区 30 栋」的「州」，同一行的抓柄原来重叠 16 像素。基础层按实际物理端点摆放，保留跨行、反选、折叠和 iOS 杆柄；搜索框、选区与候选共享保持焦点区域。[拖柄实拍](../../../packages/material2_ui/example/screenshots/m2-select-handle-dragged.png)。普通双输入也复现了触摸换框要点两次，旧框在松开时不再覆盖新焦点请求。另补上示例自定义触发器的软键盘提交，实测「青」原为 null，现提交青岛，后续无匹配不覆盖旧值。
- **长提示**：280×390、RTL、1.5 倍、键盘占 100，17 条中原来只能看前三条，滚轮无效；现在气泡 y=8..169、按钮 y=177..213，可读至最后一条。触摸拖读暂停关闭，松手后 2,999ms 仍开，3,000ms 关闭。短文不加滚动，Tab 不进入气泡；示例可[点击持续阅读](../../../packages/material2_ui/example/screenshots/m2-tooltip-details-rtl.png)。自定义正文与显式高度不代管，两侧不足一行时仍可能覆盖目标。

### 真实渲染与验证

- **Web**：旧包已有本地 CanvasKit 仍向 fonts.gstatic.com 取字，禁止出站后[全页缺字](../../../packages/material2_ui/example/screenshots/m2-web-before.png)。[新首屏](../../../packages/material2_ui/example/screenshots/m2-web-local.png)使用仅 Web 打包的 Gallery SC 字集（711 字符、301,904 字节），保留 [OFL 及再生成步骤](../../../packages/material2_ui/example/README.md#仅访问本地服务器的-web-验收)。缺资源 404 时仍能启动，但会尝试引擎回退。不是全量输入字体，也不是断开静态服务器后可启动的 PWA。
- **冷启动和导航**：Release 本地静态服务，以独立 Chromium 上下文模拟 /sample/ 子路径，拦截站外请求并禁止 Service Worker。16 组经搜索框和回车打开 32 个不同详情页，逐页记录标题像素摘要、首屏与请求，未发现站外请求或页面异常。重点人工核图包括总览、表格、开关、复选、相册、输入、[窄屏目录跳树](../../../packages/material2_ui/example/screenshots/m2-web-tree.png)及暗色 RTL 二级菜单。城市触发器最后修改后单独重建复核输入页；未声称每个子状态都离线可用。
- **亮色输入**：真实首屏像素，对白卡提示对比 3.54→4.60，侧栏边框 2.28→3.08；居中样例描边还落在半像素，两行各 1.46，单独开启像素对齐后为一行 3.08。亮色与暗色共用品牌默认色校正，不覆盖显式颜色。
- **图标按钮**：实际卡面亮色收藏静止 2.16→6.74，按住 1.77→4.57；暗卡键盘按住 2.87→3.60，上传环 3.02、波纹余辉中 3.13。相册示例可以[上传期间收藏](../../../packages/material2_ui/example/screenshots/m2-album-upload-rtl.png)、[分享](../../../packages/material2_ui/example/screenshots/m2-album-share-rtl.png)和撤回，均为本地模拟。
- **验证与交付**：core_widgets 3,503，material2_ui 387，material2_ui/example 80，win_ui 27，win_ui/example 9，合计 4,006 通过；五处静态分析无诊断。日期、选择、时间聚合子集触发超时，核实终止、未见残留，分组 5/13/4 均通过。示例下 `build/m2-ui-acceptance-22ce276.zip` 已核验 426 张图、27 份日志（含修前与过程图），Web `build/web-gallery` 与 Windows `build/windows-nightly/x64/runner/Release` 已重建，Windows 未携带 Web 字体，不覆盖默认目录。

## 2026-12-27 01:12 本地检查点（实现至 `3fcbdce`）

- **整行开关**：基础 Switch 提供标签容器，共用一次提交、键盘焦点、读屏动作和异步锁，局部测量滑块热区。回归捕获到横划标题错误提交第二次，已修；独立滑块不增加整行布局。品牌层 `M2Switch.tile` 组装 M2ListTile，轨道、轮廓和等待图标按实际卡面取色。见[窄屏 RTL](../../../packages/material2_ui/example/screenshots/m2-switch-large.png)、[拖动中](../../../packages/material2_ui/example/screenshots/switch-list-moving.png)、[等待确认](../../../packages/material2_ui/example/screenshots/switch-list-saving.png)。
- **取色与手势**：1176×926 离线 Chrome 点邮件摘要标题，波纹在滑块 (1070,427) 而非文字；按住帧上下 (1070,409 / 446) 均 #dcc5fb，四角 (±17,±17) 都是白色。关闭态轨道 #83828a 与白底由 1.97 提到 3.80；白滑块仍 #fafafa，轮廓 x=1061 合成值 #747474 为 4.67。测试引擎不同采样的边缘为 6.90，不混用。关闭总开关再点禁用子项、同步等待期间重复点击和更改其他偏好均有对照帧。
- **同前缀与大列表**：基础候选只向两边各检查至多 8 项，疑似截断才测量，按字素保留差异。320×760、RTL、1.65 倍、模拟键盘 350 下可分辨[第 29、30 栋](../../../packages/material2_ui/example/screenshots/m2-select-nearby-rtl.png)及[失焦后的选中项](../../../packages/material2_ui/example/screenshots/m2-select-nearby-blur.png)。不改业务值、语义和实际编辑文本。单选万项末尾，首次建表后打开、父级重建、定位所计散列与比较修前 20,219 次，修后回归上限 <500；这是访问次数而非耗时比。未过滤时复用索引，过滤后仍按当前候选顺序查找。多选跳过禁用且保持候选排序。
- **实际任务**：[发布团队](../../../packages/material2_ui/example/screenshots/m2-select-rtl.png)示例将负责人、三席协作组和可移除标签联动，输入「产品」回车将产品设计从协作改为负责，剩 1/3；另测标签删除、禁用、[满额](../../../packages/material2_ui/example/screenshots/m2-teams-limit-rtl.png)和重置。Win7 / Win10 搜索框跨 1190→840→640→610→320→480→838→912 保持同一编辑客户端与[组字选区](../../../packages/win_ui/example/screenshots/win10-ime-narrow.png)，另查 Alt+F、缩放、两次 Esc 还焦、窄输入前后槽、[双倍字号](../../../packages/win_ui/example/screenshots/win7-big-search.png)。模拟输入通道，不代替真机输入法。
- **回归**：core_widgets 3,505、material2_ui 397、material2_ui/example 82、win_ui 31、win_ui/example 12，合计 4,027，五处分析无诊断。M2 与 Win 的 Windows 独立 Release 均已重建，未运行或覆盖默认窗口。M2 Web Release 在 `build/web-gallery`，字集校验 711 字符、301,904 字节。并行负载下首轮浏览器脚本超时，已核实原 PID 树退出，减掉无关首页截图，分拆复测；8 次拆分检查均无外部请求或页面异常，最终构建复查多选第三项及开关按住帧，后者与上一次 PNG 逐字节相同。原始证据 `packages/material2_ui/example/build/m2-ui-acceptance-3fcbdce.zip`（182 张 PNG、9 份日志，图片解码头与压缩包校验通过，含前后对照，不含运行器、临时用户数据或进程命令行）。

## 2026-12-27 01:43 本地检查点（实现至 `bedfc63`）

- **树的首帧与实际窗口**：万行、300 宽，End 后[首帧](../../../packages/material2_ui/example/screenshots/m2-tree-tail-before.png)只有缩进和半个图标；Home 后长根标签右界到 368。原因是横轴等到帧尾才定位，且省略按深路径加宽后的整行计算。现在新挂载行在布局阶段测出前缀后即校正横轴，[尾行首帧](../../../packages/material2_ui/example/screenshots/m2-tree-tail-first.png)、[RTL 回根](../../../packages/material2_ui/example/screenshots/m2-tree-home-first-rtl.png)皆以实际图层中的标签区域逐像素对照稳定帧。离线 Web 再发现展开全部后 End 虽选定 README.md，却在画面外，需要先滚轮下翻。自然高度树现只向祖先请求露出目标行；1176×720 与 360×560 RTL 的画廊实测首、尾均可命中，[窄屏末行](../../../packages/material2_ui/example/screenshots/m2-tree-page-rtl-end.png)。
- **测宽存储**：不再给每个到过的节点保留 Map 记录并给每种宽度计数。每 64 槽一页，已测值和前缀各占一个 double，按需开页。跨度十万的两组测量只用 2 KiB；连续一万种宽度后 157 KiB，反向全回访不增加，收起只剩 100 行后为 2 KiB。仅计数值页，不含对象、控制器、迁移时同时存在的新旧页，非恒定内存。240×160 视口跨段和往返 17 次，每次构建/标签布局至多 9 行。见[回归](../../../packages/core_widgets/test/src/base_widgets/data/tree/tree_widths_test.dart)。
- **Windows AOT**：用同一[入口](../../../packages/material2_ui/example/tool/large_data.dart)和隐藏宿主对比本轮改树前后（末次外层滚动补丁不参与，基准不使用键盘）。`paths` 每进程 200 条深度 4–46 的不同路径，前三段各到访 60 条新路径，再原路反向、首尾往返。每段 60 帧。分两批交错运行，p、f 有并行编译或测试干扰，另列 q、r；两批共 32 进程，9,600 帧均按时间戳配对。q 五对跨路径末图无像素差异；r 三对 folders 末图最多只有滚动条不同。以下 build 中位/P95 单位 ms，不把耗时混合作为提速结论：

| 较低负载组 | 本轮前 | 本轮后 |
| --- | ---: | ---: |
| q 第一段新路径 | 3.931 / 6.175 | 4.074 / 6.205 |
| q 第二段新路径 | 4.040 / 6.240 | 3.879 / 5.750 |
| q 第三段新路径 | 4.119 / 6.267 | 3.990 / 6.325 |
| q 反向回访 | 4.079 / 6.917 | 3.997 / 6.125 |
| q 首尾往返 | 2.646 / 3.694 | 2.534 / 3.838 |
| r 相同目录第四遍 | 3.504 / 4.266 | 3.612 / 5.149 |
| r 开合第一目录 | 3.152 / 4.530 | 3.316 / 4.721 |

- **判断**：压缩的是测量记录，不是整个进程。q 反向回访两版阶段末 RSS 中位均 128.4 MiB。r 开合 3 对的中位数均变慢，较高负载 f 开合则为 5.870/8.749 → 4.496/7.670。需分离搬页、投影和重排成本；尤其不能把反向回访的小幅变化宣传成普遍提速。
- **表格**：80 行过滤到 3 行时，即使末行仍在相同位置，旧范围先生成空窗口仍会中断组字。改为按新末尾夹取窗口，用稳定业务键跟随仍在编辑的行；跨 2,000 行重排时挂载少于 20，主动滚出或删除仍回收。输入框里按 End 不再让表格跳行。[成员示例](../../../packages/material2_ui/example/screenshots/m2-table-filter.png)增加开发筛选、隐藏选择数和待办编辑，仅写本次改过的字段，避免把后台更新的待办 9 覆盖回 4。Chrome 实测清除隐藏选择、修改角色、把第三行待办改为 9 后置顶且勾选保留。
- **多选**：[大字 RTL](../../../packages/material2_ui/example/screenshots/m2-teams-narrow.png)、[满额检索](../../../packages/material2_ui/example/screenshots/m2-teams-limit-rtl.png)。宽度不足才显示首项与余数；极窄仅显示折叠数。264→540→240 调宽首帧、长首项 29/30、组字、Ctrl+C 和语义均验证。三选、表尾开始，100/10,000 项在建索引后打开、重建、End、连续五次上移的业务值散列/比较分别同为 449、360、187、814 次，均挂载 6 行；不代表帧耗时。
- **菜单与 Win**：Enter 执行命令同步移焦时，取消路径截短正在遍历的目标表，实际抛 ConcurrentModificationError。仅改键盘配对，整条取消不再截短正在冒泡的列表，祖先只收一次取消。回归 Enter、数字区 Enter、Win7/10 菜单；[排序后](../../../packages/win_ui/example/screenshots/win7-sorted.png)与[删除后](../../../packages/win_ui/example/screenshots/win10-previous.png)继续键盘操作，展示行跳过 Tab，320×280 双倍字号的[查看全部](../../../packages/win_ui/example/screenshots/win7-empty.png)不再溢出 4 像素。
- **交付**：core_widgets 3,511、material2_ui 402、material2_ui/example 87、win_ui 33、win_ui/example 16，合计 4,049；五处静态分析及最后改动的树和测试无诊断。Web 字集校验 711 字、301,904 字节，无需更新。10 轮本机 Chrome 断外网测试无外部请求或页面异常，末轮重建后确认键盘 End 不需滚轮即可看到 README.md。Win 与 M2 独立 Windows Release、M2 Web Release 已更新，未覆盖默认窗口。原图、原始逐帧 CSV、分段统计和离线请求日志在 `packages/material2_ui/example/build/m2-ui-acceptance-bedfc63.zip`（282 张 PNG、32 份 CSV、14 份日志，已校验压缩包，包含缺陷对照）。

## 2026-12-27 02:12 本地检查点（实现至 `3273b26`）

### 万行树：单分支开合与标签

- [基础树](../../../packages/core_widgets/lib/src/base_widgets/data/tree/README.md) 原来收起第一个目录连同两次索引校验要读业务键哈希 10,103 次。现在复用行入口，插入或移除连续区间；未变化的整页不复制，隐藏分支只更新展开状态。跳过投影、批量变更仍可按稳定键同步。旧快照可读，但不会串持历史列表。**不是 O(1)**：仍复制可见列表、重排后缀下标，未对齐的后缀测量页会重排。回归断言同一例少于 50 次，并以 4 个种子共 2,000 轮混合操作独立核对深度、索引、隐藏节点、已测槽位和峰值。
- 与 `cd01b99` 对比，Windows AOT、100 个目录各 99 个子项。微测每组先预热 40 次，交替开合 200 次，5 对进程，每侧每组 1,000 个样本。**投影加测量迁移，不是整帧**。首目录稀疏测量（每 170 行测 17 行）P50/P95 从 660/863 到 210.5/304 µs；预先测满首目录从 1,273/1,588 到 463/592 µs，中间 1,255/1,529 到 281.5/371 µs，尾部 1,220/1,523 到 126/160 µs。数值页分配峰值仍为 157 KiB，不含 Dart 对象。
- 实际渲染使用 [large_data.dart](../../../packages/material2_ui/example/tool/large_data.dart)，900×600 隐藏窗口，交替先后顺序。5 对 `folders`，每侧 300 个开合帧，build 中位/P95 **3.192/4.483 → 2.904/3.963 ms**，5 对中位均降低；raster 1.050/1.475 → 1.024/1.539 ms，长尾并未一起改善。另 3 对 `paths` 首尾 build 2.399/3.126 → 2.356/2.778 ms，首组远跳 P95 略升 5.238 → 5.293。8 对末帧差异只在滚动条或完全相同，不推断其他平台帧率。
- 基础 `TreeStyle.labelReserve` 默认 48，M2 按 6 个缩放后的字号留位；生成器仅更新树样式。300 宽实拍比较 4 组间距：保留原 20 缩进，默认字号从 pho… 到 photo_jou…，collection、suzhou 完整，最上方展开箭头仍能点击。验证 [LTR](../../../packages/material2_ui/example/screenshots/m2-tree-end.png)、[RTL](../../../packages/material2_ui/example/screenshots/m2-tree-end-rtl.png) 与[远跳首帧](../../../packages/material2_ui/example/screenshots/m2-tree-tail-first.png)，保留省略而非声称长文件名全部可辨。

### 键盘、软键盘与嵌套弹层

- **成员编辑**：[标题与必填项](../../../packages/material2_ui/example/screenshots/m2-table-editor-large.png) 使用 20/500 标题、标准操作最低 48。320×760、RTL、1.5 倍字，IME 360 转横屏 760×320、IME 154：原先待办在 y=257–313，正文可见区止于 104；现在能看到[当前草稿](../../../packages/material2_ui/example/screenshots/m2-editor-ime-count.png)和[首错与操作区](../../../packages/material2_ui/example/screenshots/m2-editor-ime-error.png)。打开角色菜单后 Escape 先退菜单再退弹窗。[示例回归](../../../packages/material2_ui/example/test/table_editor_test.dart) 复现候选显示周明却写回周言、单独负号仍提交旧值；显式保存会确认合法候选，空白、负号与 100 留在表单，取消不写回。
- **日期与时间**：触发器激活时接焦，不再退出后唤起上一个输入框的连接；程序化打开、外部接焦和禁用/只读分别验证。时间盘合法起手独占拖动，取消/第二指撤回；中心空白仍交给滚动。原来竖拖 9→12 移动了外层且只选到 10。320×760、1.5 倍字、RTL、IME 420 时压缩标题，184 直径的盘面 y=78–262，[松开转到分钟](../../../packages/material2_ui/example/screenshots/m2-clock-ime-drag.png)，6 点完整命中。[键盘 09:30:00 → 10:35:55](../../../packages/material2_ui/example/screenshots/m2-clock-ime-keys.png) 不用先 Tab 七次，连续 Enter 不越过确认；更短视口仍可双向滚动。
- **Win**：原先 F10、Alt+F 等抢走编辑器焦点，组字中的文件搜索 2 条变成 0 条。现在 [输入法仍持有候选](../../../packages/win_ui/example/screenshots/win7-menu-composing.png)，确认后再导航；二次鼠标/键盘切换归还本轮触发控件。60 项菜单 F10 → ↑，320 宽时末行从 y=1,895 移到 306，回车前[最后一项已经可见](../../../packages/win_ui/example/screenshots/win7-menu-end.png)。以上输入法与旋转使用 Flutter 测试通道模拟，不是物理设备或系统输入法实测。

### 回归证据

- 五处分析无诊断；core_widgets 3,517、material2_ui 408、material2_ui/example 89、win_ui 39、win_ui/example 16，合计 **4,069**。Windows M2 与 Win 独立 Release、M2 Web Release 重建；离线字集 711 字、301,904 字节，无需增补。
- 本机 Chrome 断外网 18 轮，无外部请求或页面异常。实测拖动表盘并确认 12:30，键盘调整到 10:35，Tab/Shift+Tab 圆形轮廓，成员编辑验证与排序、目录开合后 End。重验原始波纹问题：邮件标题按住，浅色 LTR 滑块上下 #dcc5fb、暗色 RTL #3d3a4f，四角分别与卡面 #ffffff、#252431 一致；禁用后不亮，拖动波纹跟随。明暗顶栏圆按钮按住四角也保持背景。
- 本机 `packages/material2_ui/example/build/m2-ui-acceptance-3273b26.zip`：571 张 PNG（含缺陷对照和布局试验）、26 份原始 CSV、23 份日志，另含基准探针、差分测试与统计脚本。已复验 ZIP 校验及图片可读性。

## 2026-12-27 02:42 本地检查点（实现至 `c672923`）

### 表单提交和焦点归属

- 把显式确认收回[基础表单](../../../packages/core_widgets/lib/src/base_widgets/forms/form/README.md)。`submit()` 先按编辑器规则结束组字、检查未完成数字，再校验并显露错误；`validate()` 仍然只读模型。保留无效草稿，不会因聚焦前面另一个错误就把负号静默还原为旧的 7。覆盖改回同数值、同帧重置/外部更新、解绑和重复提交。这个方法不是事务；弹窗依然编辑独立副本，取消不合并。
- 报名和成员编辑删掉逐项确认、手动找错与焦点管理。320×680、暗色 RTL、1.6 倍字号，[首错](../../../packages/material2_ui/example/screenshots/m2-form-first-error.png)从 y=-124.4…-66 回到 307…365.4，焦点可继续输入；可见组字「安琪」不再按旧值「安然」提交，[回执](../../../packages/material2_ui/example/screenshots/m2-form-receipt.png)主动显露。Chrome 直接保存 [8.5](../../../packages/material2_ui/example/screenshots/m2-editor-fraction.png) 留在编辑框并报整数错误，填 9 正常保存、重排。Tab 完全离开数字框后，按照已有精度规则先显示 9，再保存 9；不改基础步长语义。
- 编辑器仍跟踪内部焦点以维持输入连接，但仅在自己持有主焦点时处理按键。之前 Tab 到清除后 Backspace 删除正文、Enter 提交而不是清除；现在 Enter/空格只激活清除并回到输入框，Ctrl+Z 恢复。M2、Win7/10 均有验证。

### 弹层和日历

- 选择面板不足一行时，高亮原来在 y=64、74 之间反复跳，首次探针超时，按进程身份终止并复查。基础层在布局时确定滚动位置，M2 只压缩默认留白，不覆盖自定义样式。字号变化首帧不再错误展示第 20…23 项；按下后立即、16ms、32ms 抬起均命中 30，没有误点保存。760×320 键盘 180，[面板](../../../packages/material2_ui/example/screenshots/m2-select-ime-panel.png) y=66…132，单项 69…129；[选择返回](../../../packages/material2_ui/example/screenshots/m2-select-ime-choice.png)。Escape 逐层退出，M2Dialog 显露返回目标，键盘上沿 166 时目标从 157.6…217.2 移至 40.4…100。
- 横屏日期草稿移到侧边，旋转保留浏览月份，翻月避开禁用日；760×320、RTL、1.65 倍、键盘 154，闰日跨到 [3 月 1 日](../../../packages/material2_ui/example/screenshots/m2-date-ime-next.png) 从 y=-146.9…-105.7 回到 13…54.1，[返回](../../../packages/material2_ui/example/screenshots/m2-date-ime-return.png)从 189…230 回到 55.9…97。日期/时间字段在默认 200 宽优先完整展示；112 宽仍可能省略，读屏值完整。
- 离线检查不能只看标题。实际打开 Web 月历才发现星期与年月缺字且请求站外字体：局部 Material 主题丢失宿主字体链，字库本身不缺字。修复后[月份、星期](../../../packages/material2_ui/example/screenshots/m2-date-web-offline.png)和年份网格均正常。实测浅色跨年选中 2027-01-01，暗色 RTL 翻至次年 1 月。

### Win 与回归

- 原来滚到底再搜索，键盘删除可能命中屏幕外的首项。现在筛选、清空、新建、删除撤销和排序后跟随选中行。320×760 键盘上沿 340，[查看全部](../../../packages/win_ui/example/screenshots/win10-search-target.png)从 y=452…485 移至 175.5…208.5。[Win7 短屏](../../../packages/win_ui/example/screenshots/win7-compact-search.png)与 [Win10 文件编号](../../../packages/win_ui/example/screenshots/win10-numbered-files.png)保留区分信息，读屏仍是全名。两倍字号只剩 100 高时需收键盘才能完整看首行。
- 五处分析无诊断；core_widgets 3,526、material2_ui 421、material2_ui/example 90、win_ui 41、win_ui/example 24，合计 **4,102** 通过。M2 与 Win 独立 Windows Release、M2 Web Release 重建。
- Chrome 禁外网 20 轮，1 轮复现上述缺字，其余 19 轮无站外请求，均无页面异常。 本机 `packages/material2_ui/example/build/m2-ui-acceptance-c672923.zip` 含 1,220 张 PNG（含修前及过程图）、20 份浏览器日志和回归摘要；已检查 ZIP 校验与图片可读性。

## 2026-12-27 03:11 本地检查点（实现至 `d64ad2d`）

### 只撤销确认过的编辑

- 复现了两个独立问题：候选接在普通输入后，会被并入上一步；主动清空又会先将候选转成历史。Win 先输入「项目」再[组字 jihua](../../../packages/win_ui/example/screenshots/win10-search-composing.png)，清除并 Ctrl+Z，原来得到「项目jihua」及 0 条结果。现在 [Win7](../../../packages/win_ui/example/screenshots/win7-search-undo.png) 和 [Win10](../../../packages/win_ui/example/screenshots/win10-search-undo.png) 都恢复「项目」和 2 条结果。提交「计划」再撤销也不需要示例手动切断历史。
- 在[编辑缓冲区](../../../packages/core_widgets/lib/src/cores/editable/document/edit_buffer.dart)复用本轮替换记录，不为每次组字备份全文。普通失焦、显式确认仍走输入规则。清空、外部覆盖、切到只读或禁用先取消候选，不触发格式化回写；Windows 模拟平台日志检查没有多余的 setClient。禁用期间拒绝迟到输入。更换通知器、表单重置或改绑字段使用独立文档，旧内容不能通过撤销写入另一条记录；同一字段赋值仍能撤销。修复了换绑后误把光标放到开头的回归。
- 反向跨行选区、撤销后再组字并取消、格式化拒绝替换、只提交候选尾部的限长与代理对均有[确定性测试](../../../packages/core_widgets/test/src/cores/editable/input/ime_history_test.dart)。随机探针种子 41257 的第 233 号场景还暴露了首帧重选同文的问题；保留首次选区到组字真正结束，修后 8,000 轮、64,000 个步骤通过。
- Chrome 输入通道实测：成员「陈屿」追加候选再清除、撤销，结果由「陈屿jihua」变成[仅陈屿](../../../packages/material2_ui/example/screenshots/m2-web-undo-member.png)。报名输入 Li → 组字 han → 确认 Han，撤销原先清空整框，现在保留 Li；昵称超长候选确认后限制为 12，撤销还原 4。另复现新建相册仍读取旧 onChanged 的问题：Li + han 点创建只保存 Li，单独候选还会报空。改用同一份路由草稿和 M2Form.submit，移除手工弹窗状态类和遮挡按钮的警告层；实测分别创建 Lihan、han，空白时[就地报错](../../../packages/material2_ui/example/screenshots/m2-album-inline-error.png)，改正后回车和取消重开均通过。

### 极短视口与长文件名

- 报名首错持焦期间追踪视口变化，不给每个字段挂监听。320×680、1.6 倍、键盘上沿 280，[姓名错误](../../../packages/material2_ui/example/screenshots/m2-form-insets-error.png) y=290.2…324.2 → 164.4…198.4。760×320、2 倍、键盘上沿 166，[转向](../../../packages/material2_ui/example/screenshots/m2-form-turn-error.png)后输入框 y=221.8…289.8 → 64…132。首帧框可见，错误下一帧归位，102 高时下方留白裁去 6 像素，字形完整。键盘提交接续[单选焦点环](../../../packages/material2_ui/example/screenshots/m2-form-radio-focus.png)，Space、Tab、Space 可依次修正单选和复选；鼠标提交不强行点亮焦点环。
- [短屏确认弹窗](../../../packages/material2_ui/example/screenshots/m2-dialog-compact-landscape.png)在 2 倍 RTL 760×320 / IME154 输入 y=−14.2…53.8 → 21…89，两个按钮 y=104…152；[自带滚动](../../../packages/material2_ui/example/screenshots/m2-dialog-custom-scroll.png)也保留组字。460×300 / IME190 仅剩 90 高时，原来 Tab 到确认却只看得到取消，现在[当前操作](../../../packages/material2_ui/example/screenshots/m2-dialog-scroll-confirm.png)随焦点可见；非焦点内容无法同时容纳时仍需滑动。
- 树只对省略的默认文本行提供提示，基础层控制停留、回收和裁剪判断，M2 提供外观。整树共享计时器；[鼠标](../../../packages/material2_ui/example/screenshots/m2-tree-preview-hover.png)和[键盘](../../../packages/material2_ui/example/screenshots/m2-tree-preview-end.png)可以区分 002、119、120。双倍字号、五千行 End 构建少于 40 次。Chrome 264 宽实测[提示 placeholder.png](../../../packages/material2_ui/example/screenshots/m2-tree-web-hover.png)后点击被覆盖的 cover.jpg 仍选中后者，移出可收起；键盘定位后 Escape 可收起。

### 回归证据

- 五处静态分析均无诊断；core_widgets 3,545、material2_ui 432、material2_ui/example 96、win_ui 41、win_ui/example 26，合计 **4,140** 项通过。M2 与 Win 独立 Windows Release、M2 Web Release 已重建。
- 本机 Chrome 断外网 32 轮（含修复前对照和中间版），无站外请求或页面异常。 `packages/material2_ui/example/build/m2-ui-acceptance-d64ad2d.zip` 含 999 张过程与对照 PNG、32 份浏览器日志、随机探针与回归摘要，已复核压缩包及图片。

## 2026-12-27 03:40 本地检查点（实现至 `abd73d6`）

### 预览退出与输入焦点

- Chrome 复现：树未持焦时悬停 placeholder.png，Escape 后仍挡着 cover.jpg；分享按钮提示也不消失。自动悬停、长按、树标签和选区更多操作现在只在打开时共享一个按键入口，[关闭后](../../../packages/material2_ui/example/screenshots/m2-tree-web-escape.png)焦点和选择不变，鼠标在同一行微移不重开。实测在对话框里打开菜单再悬停：先退出提示，再退出菜单，最后关闭对话框；新菜单和前台路由优先。纯手动提示不加入，原作用域内的子控件仍能否决。
- 剪切「陈屿」时[等待写入成功](../../../packages/material2_ui/example/screenshots/m2-member-cut-pending.png)才删原文。平台拒绝、选区移动再复位、禁用和改绑均不再误删。连续两次粘贴先返回旧数据，原来旧结果覆盖第二次；现在只收[最新请求](../../../packages/material2_ui/example/screenshots/m2-member-paste-latest.png)。已送往系统的写入不可撤回，验证为模拟剪贴板通道。
- 延迟提交后台路由，原本在前台输入「孟诚」会写进旧表单；现在[前台持焦](../../../packages/material2_ui/example/screenshots/m2-form-background-typing.png)，后台仍校验但不抢焦、不滚动。透明层、嵌套导航、[多页共享表单](../../../packages/material2_ui/example/screenshots/m2-form-shared-active.png)、IndexedStack、预加载和露出部分邻页的 PageView 均已复核。外层只剩 100 高，原来只看到输入框，现在[输入和错误文字](../../../packages/material2_ui/example/screenshots/m2-form-nested-short.png)在 y=0…88 内。

### 下拉与选区不被键盘挡住

- 键盘出现时，正文已经消耗了底部遮挡，Portal 的边距快照可能不更新。现在由活动的定位层直接订阅根 Overlay 对应的 MediaQuery，不给每个触发器加监听。元素、指针面板、选区菜单和工具条、放大镜统一使用实际边界。两倍 DPR 逐帧验证升降与带键盘打开再关闭，面板不重建正文。选区右键菜单可用底边实测从错误的 600 恢复到 360；更多操作从 632 到 392。
- 320×760、1.5 倍、RTL、IME400，[最后一项 iOS](../../../packages/material2_ui/example/screenshots/m2-dropdown-ime-upwards.png)从 y=506.7…562.7 移至 218.7…274.7，输入 y=278.7…334.7。550×270 横屏原来点击清除会误选 iOS；现在[末项](../../../packages/material2_ui/example/screenshots/m2-dropdown-landscape-last.png)可滚至 y=118…174，输入仍在 178…234，组字 hang 时[清除](../../../packages/material2_ui/example/screenshots/m2-dropdown-landscape-clear.png)恢复空值。
- 输入候选导航和确认交还平台，不再因方向键跳到「导出格式」并打开 PDF 菜单。示例支持方向键、高亮跟随、回车、软搜和自由输入。Chrome 验证 D → ↓ ↓ Enter 得 Android、Da → Escape → Enter 仍是 Da。订单运费 8 → 24 → 候选 26 → 重置 → Ctrl+Z，合计不再回到 ¥123，保持[¥105](../../../packages/material2_ui/example/screenshots/m2-order-reset-undo.png)。
- 五处分析无诊断；core_widgets 3,572、material2_ui 435、material2_ui/example 102、win_ui 41、win_ui/example 26，共 **4,176** 项通过。两套独立 Windows Release 和画廊 Web Release 已重建。离线 Chrome 16 轮无站外请求和页面异常，含 3 轮抽屉定位校准，不算功能通过。已校验本机 `packages/material2_ui/example/build/m2-ui-acceptance-abd73d6.zip` 中 155 张图及日志。

## 紧凑开关与示例代码（2b58d81，旧方案）

下方 28×14 轨道、14 行程仅记录该版本。现版按 `el` 的 `8530886d` 恢复了 24×14 轨道、24 行程和圆形投影，见[开关实测](../../../packages/material2_ui/example/README.md#开关的外观与行程)。

- [同倍率对照](../../../packages/material2_ui/example/screenshots/m2-switch-comparison.png)从左到右：Flutter M2、调整前、调整后。数字是总视觉宽度 / 圆心行程，不是点击区。圆点仍为 20，轨道从 38×14 缩至 28×14，行程 24 → 14，总宽 44 → 34。保留 48×48 独立热区与直径 44 的圆形反馈。Chrome 1.75 倍[悬停开启](../../../packages/material2_ui/example/screenshots/m2-switch-compact-hover.png)与[关闭](../../../packages/material2_ui/example/screenshots/m2-switch-compact-off.png)。短拖 6、7 不提交，8 切换；自定义宽 34/43 先复现行程为零，再验证 LTR/RTL、20 宽父容器与 48 宽热区。
- [总览](../../../packages/material2_ui/example/screenshots/m2-code-overview.png)四张卡均可独立开合。32 个详情页分八组实际打开、复制、收起 34 段，对照剪贴板通道返回的全文；[同页两段](../../../packages/material2_ui/example/screenshots/m2-code-two-demos.png)分文件。另取 38 份展示源码作为独立库交给 Flutter 前端编译，零错误。源码是可嵌入组件，不含应用入口。Windows 和 Web Release 的 41 份源码资源均逐文件比对通过。
- 确认 Tab、回车、空格、单一读屏名称和展开状态，320 宽 RTL 1.65 倍字号下重试和横向拖动。Chrome 冷启[窄屏深色](../../../packages/material2_ui/example/screenshots/m2-code-narrow.png)与[桌面复制、滚动](../../../packages/material2_ui/example/screenshots/m2-code-copy.png)无外站请求或页面错误，收起首屏未下载代码与等宽字体。
- 五处静态分析无诊断；core_widgets 3,574、material2_ui 437、material2_ui/example 114、win_ui 41、win_ui/example 26，共 **4,192** 项通过。本机 `packages/material2_ui/example/build/m2-ui-acceptance-2b58d81.zip` 已校验，含 74 张截图、14 份日志与摘要。

## 验收边界与下一批

- 原生 PageView 直接 jumpToPage 且旧编辑器仍持主焦点时，即使完全不提交表单，IME 变化也可能把页面拉回旧编辑器；主动转移焦点或 M2Tabs 未见。需区分用户换页与主动请求显示。还需复查正在组字且悬停异处提示时 Escape 优先级、树的自定义内容和触屏长文件名。Chrome 为协议输入，Windows 为模拟通道与真字体，未实测物理候选窗、系统读屏器。
- 继续只在本分支独立工作，不动用户窗口，不切换、合并或推送。
