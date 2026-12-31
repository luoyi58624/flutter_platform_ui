# Android · Material 2 / 3 组件画廊

本目录是独立的 `m2_example` 应用，不是另一个组件库。依赖 [android_ui](../README.md) 的公开入口，不需要原独立仓库。

包含 Android、iOS、Windows、macOS、Linux 和 Web 工程。在本目录执行 `flutter pub get`，用 `flutter devices` 查看设备，再运行 `flutter run -d <设备 ID>`。例如连接 Android 手机后指定其设备 ID，或使用 `flutter run -d windows`、`flutter run -d chrome`。仅构建 Android 调试安装包可执行 `flutter build apk --debug`。

- [应用入口](lib/main.dart)：ComponentProvider、AndroidComponents、局部配色、暗色和 RTL。
- [组件索引](lib/src/catalog.dart)：34 个示例。宽屏显示侧栏，窄屏从顶栏的菜单按钮打开目录。按中文名、类型或目录 ID 搜索；按回车或软键盘搜索键只打开唯一命中或精确同名的示例，多个模糊结果不自动跳页。
- 总览中的输入框、保存、重置、通知开关、排序菜单都可以直接操作。点击卡片标题旁的箭头查看详细用法。

## 切换版本

顶栏显示当前版本，旁边的 **M3** 或 **M2** 按钮切换到另一版。不需要重启应用；月亮 / 太阳独立切换亮暗。M2 保留画廊的自定义配色，M3 直接使用组件包预设。

1. **总览**：输入项目名称，关掉消息通知再换版本。字段和开关保留原值，注意看填充、下划线、圆角和滑块尺寸。
2. **操作 → 按钮**：在「外观与语义色」切换填充、色调、描边和文字，比较无类型按钮与指定 `type` 的按钮。
3. **布局与反馈 → [导航栏](lib/src/examples/navigation.dart)**：悬停并按住「收藏」，比较圆形反馈的边缘。点顶栏爱心，左右拖动正文，再切换版本。对比[同一页的 M2](screenshots/m2-navigation.png) 和 [M3](screenshots/m3-navigation.png)，选中的页面和节目不变。
4. **表单**：打开[日期选择](screenshots/m3-date_picker-phone.png)和[时间选择](screenshots/m3-time_picker-phone.png)，查看 M3 的高层表面、标题和选中单位。
5. **数据展示 → [标签页](lib/src/examples/tabs.dart)**：左右拖动频道卡片或点标题换台，开关「激活项居中」比较滚动距离。两侧箭头只移动标题，不切换频道。下方草稿演示自然高度与状态保留。查看[联动实录](../../../docs/docs/android_ui/tabs.gif)。

![Material 3 桌面画廊](screenshots/m3-desktop.png)

[M3 深色](screenshots/m3-dark.png) · [M2 桌面](screenshots/m2-code-home.png)

[窄屏总览](screenshots/m2-phone.png) · [深色模式](screenshots/m2-dark.png) · [弹出菜单](screenshots/m2-popup.png) · [RTL 菜单](screenshots/m2-menu-rtl.png) · [语义色按钮](screenshots/m2-button-wide.png)

<a id="ripple"></a>

## 波纹对照

打开 **操作 → 按钮 → 外观与语义色**，在[波纹对照](lib/src/examples/button_variants.dart)中按住左边缘再松开。三颗基础按钮使用相同的颜色、尺寸和圆角。第一颗固定 M2，第二颗固定 M3，第三颗跟随顶栏。点击任一颗，下方会显示对应的扩展写法。

![同一落点，左侧 M2 纯色扩散，右侧 M3 颗粒扩散](../../../docs/docs/android_ui/ripple.gif)

## 顶栏更多菜单

在「操作 → [更多菜单](lib/src/examples/more_button.dart)」里打开顶栏三点。两行仅切换当前版本的默认样式和 Material UI 自定义样式。两套配色和圆角都使用同一组 AndroidButton，保留点击次数，不加载官方按钮。

![浅色更多菜单](screenshots/m2-more.png)

[手机实际宽度](screenshots/m2-more-mobile.png) · [暗色](screenshots/m2-more-dark.png) · [切换到 Material UI 配色](screenshots/m2-more-switched.png) · [320 宽、RTL、1.5 倍字号](screenshots/m2-more-large-rtl.png) · [交互与几何测试](test/more_button_example_test.dart)

常规字号下，桌面和手机的菜单都按内容定宽，不随按钮列数铺满预览。面板 196 × 112，顶边和末端各留 4（RTL 靠左），文字起边 16，勾选框中心距末端 40。菜单宽度可随文字实际宽度增加。

## 查看与复制示例代码

在每个演示下方点「查看代码」，或按 Tab 聚焦后用回车、空格展开。源码在按钮下方展开，加载完成不会自动滚动页面。总览的四张卡片和 34 个详情页都能操作；[按钮](screenshots/m2-code-two-demos.png)、列表行和开关各有两段演示，分别展开。可以[同时对照](screenshots/m2-code-overview.png)，收起不重置演示状态。源码默认折行；[窄屏](screenshots/m2-code-narrow.png)下可关闭换行横向阅读。[复制](screenshots/m2-code-copy.png)取整段代码，不只取当前可见的行。

每段都是一个 Dart 库，不是带 `main()` 的完整应用。放到已按[应用入口](lib/main.dart)注册 `ComponentProvider(components: const AndroidComponents(), …)` 和本地化的工程中，使用对应的示例组件即可。复制时会把示例私有导入换成公开导入，并在末尾补齐用到的卡片或加载辅助组件。不同示例请分文件保存。

[源码面板](lib/src/widgets/demo_code.dart)按需读取应用内打包的真实示例文件，不请求仓库。更新了资源声明的旧进程需先停止，在本目录执行 `flutter pub get` 并重新 `flutter run`；仅热重载不能保证资源同步。

## Web 验收

执行 `flutter build web --release --no-tree-shake-icons`，在 `build/web` 启动静态 HTTP 服务。检查标题「组件总览」、侧栏、弹出菜单、日期选择和窄屏抽屉搜索「树」。部署到子目录需传相应的 `--base-href`。

组件和画廊都不指定正文字族。默认构建的 `build/web/assets/FontManifest.json` 只有 Material 图标。若加 `--no-web-resources-cdn` 将引擎资源放在本地，当前 Flutter SDK 会自行附带一份 Roboto 作为默认回退。这不保证离线时所有中文字符都能显示。

## 波纹边界回归

![顶栏切换主题按钮，鼠标按住 280 毫秒](screenshots/m2-held.png)

[顶栏实测](test/app_bar_ripple_test.dart)对比悬停、按住与松开三帧。普通布局断言只能测出直径 64，不能发现中间的 Stack 把圆切成了 48×48 的方块。波纹层只定位，裁剪交给宿主；在距圆心约 28 的八个方向取样，确认波纹已扩散，同时检查圆外四角和松开后的底色。另见[内嵌按钮与圆角宿主](../test/ripple_actions_test.dart)、[选择控件与开关](../test/ripple_controls_test.dart)。

### 按钮、菜单与列表

打开「表格 → 编辑成员」，[按住取消](screenshots/m2-member-actions.png)。默认文字按钮的背景和波纹高 36，热区与读屏区域高 48，背景下沿距面板底部 8。文字和描边按钮的波纹为 25%，鼠标悬停另有 4% 底色。[按钮像素](../test/button_press_test.dart) · [实际弹窗](test/table_editor_test.dart)

列表行与菜单命令只绘制一圈波纹。列表合并旧版的 7% 按压底色与 10% 波纹，菜单合并 12% 与 25%；扣除已有的选中、悬停或焦点色。默认白色卡片上，手指按住和鼠标按住普通列表行都应得到 `#DBDBDB`，菜单命令为 `#A8A8A8`。见[明暗主题的像素回归](../test/menu_surface_test.dart)。

### 开关的外观与行程

「表单 → 开关」下方的[独立开关](lib/src/examples/switch_states.dart)依次是开、关、禁用。默认轨道 24 × 14，滑块直径 20，圆心移动 24，静止时可见总宽 34。热区 48 × 48；按住时的圆形反馈跟随滑块，切换耗时 250 毫秒。高对比度模式才默认加描边。

![开、关、禁用](screenshots/switch-row-idle.png)

[按住](screenshots/switch-row-pressed.png) · [切换中](screenshots/switch-row-moving.png) · [切换后](screenshots/switch-row-settled.png)

### 开关放进列表之后

| 悬停 | 按住 | 动画中 | 拖到中点 | 取消回弹 |
| --- | --- | --- | --- | --- |
| ![悬停](screenshots/switch-list-hover.png) | ![按住](screenshots/switch-list-pressed.png) | ![移动](screenshots/switch-list-moving.png) | ![拖住](screenshots/switch-list-dragging.png) | ![取消后](screenshots/switch-list-cancelled.png) |

[开关实测](test/switch_states_test.dart)从总览和详情页的整棵渲染树截取局部，而非用样式参数推断结果。按滑块每一帧的实际中心定位，在圆内与外接方框的四角分别取样。横向拖动时滑块、轨道和光晕随距离变色，正拖和回拖停在同一位置时颜色一致。松手时越过中点才提交，取消则从当前颜色和位置回弹。列表里的总开关可暂时禁用子项，异步同步期间仍能更改其他偏好。另见[静止](screenshots/switch-list-idle.png)、[禁用](screenshots/switch-list-disabled.png)和[等待保存](screenshots/switch-list-saving.png)。

用 `AndroidSwitch.tile` 时，从标题或说明处按下也应在**滑块**处看到圆形反馈。横划标题不提交，拖动只从滑块区开始。用 Tab 进入整行再按空格，只应切换一次。关闭“接收通知”再点“邮件摘要”，重新开启后偏好不应改变。

## 从操作结果复核

以下链接指向 **画廊实际页面**，不是独立重画的控件样张。窄屏版先保留可执行的操作，再按空间移到详情或允许换行。

| 场景 | 操作和证据 |
| --- | --- |
| 列表行 | [行程与详情](screenshots/m2-list_tile-rtl.png) / [320 宽大字](screenshots/m2-list_tile-large.png)。点不同的行程，时间和图标不应跳动；详情分隔线与标题起边对齐。点「集合时间」打开确认框。 |
| 命令菜单 | [桌面级联](screenshots/m2-menu-sort.png) / [深色 RTL](screenshots/m2-menu-rtl.png)。选中「项目排期」，复制名称、收藏，再按大小排序，确认星标和选择随文件移动。[行尾菜单](screenshots/m2-popup_menu-open-rtl.png)选择「下方靠左」并开启「覆盖目标」，下移文件时菜单应在原处淡出。同一文件再打开应能上移。见[实际画廊交互回归](test/list_menu_example_test.dart)。 |
| 项目成员 | [桌面](screenshots/m2-table-wide.png) / [窄屏](screenshots/m2-table-rtl.png) / [展开详情](screenshots/m2-table-detail-large.png) / [编辑成员](screenshots/m2-table-editor-large.png)。勾选后排序、[筛出开发成员](screenshots/m2-table-filter.png)，清除选择也应清除已隐藏的选中项。编辑待办数，核对行按排序重排；改成非开发角色后该行退出筛选。单次保存只写改动字段，另见[并发回写测试](test/table_example_test.dart)。 |
| 深层目录 | [End 到第十二级](screenshots/m2-tree-end.png) / [RTL 暗色](screenshots/m2-tree-end-rtl.png)。方向键回上级，Home 回根，确认文字不越过图标。再看万项首尾跳转：[End 修复前首帧](screenshots/m2-tree-tail-before.png) → [修复后首帧](screenshots/m2-tree-tail-first.png) → [RTL 的 Home](screenshots/m2-tree-home-first-rtl.png)。实际画廊中展开全部后，先选择文件再按 End，确认[末行进入页面](screenshots/m2-tree-page-rtl-end.png)，不依赖手动滚轮。[键盘和像素回归](test/tree_navigation_test.dart)。 |
| 相册项目 | [树形目录](screenshots/m2-tree-wide.png) / [RTL 与只读节点](screenshots/m2-tree-rtl.png)。试用方向键、点击箭头、选择文件，核对路径。另见[备份多选](screenshots/m2-checkbox-large.png)和[通知开关](screenshots/m2-switch-large.png)。 |
| 键盘单选 | [跨行调密度](screenshots/m2-radio-focus.png) / [在对话框里选择城市](screenshots/m2-dialog-radio-focus.png)。Tab 进入当前选择，方向键切换，Tab 移出选择组。关闭对话框不提交，确认才写回。[预览实测](test/choice_examples_test.dart)、[草稿与整行命中](test/dialog_example_test.dart)。 |
| 邀请函 | [按钮组排版](screenshots/m2-button_group-large.png)。试下居左再加斜体、下划线；字号按钮到上下限禁用，重置同时还原标题样式和三种选择。[键盘、触摸与局部更新](test/button_group_example_test.dart)。 |
| 报名按钮 | [样式对照](screenshots/m2-button-wide.png) / [等待确认](screenshots/m2-button-wait-large.png)。收藏、报名、停止等待、重新确认再取消，名额不能重复扣减。[交互测试](test/button_example_test.dart)与[实际加载环对比度](../test/button_contrast_test.dart)分开验证。要从可点击状态按下，不能只挂载静态加载态。 |
| 相册图标按钮 | [上传中](screenshots/m2-album-upload-rtl.png) → [完成后分享](screenshots/m2-album-share-rtl.png)。上传期间重复点击不得重启；收藏仍可切换，撤回云端副本后不能继续分享。示例仅作本地模拟。[流程测试](test/icon_button_example_test.dart)与[卡面取色](../test/icon_button_test.dart)。 |
| 发布团队 | [单选与多选](screenshots/m2-select-rtl.png) / [窄屏大字](screenshots/m2-teams-narrow.png) / [已满三项](screenshots/m2-teams-limit-rtl.png)。搜索“产品”并回车，产品设计转为负责人，协作只剩质量保证。关闭标签、补满三项、检查锁定选项，再重置。[联动测试](test/select_example_test.dart)。多选在放不下时按模型顺序展示首项和隐藏数，极窄时可仅显示 `+N`。搜索、全选复制和读屏仍用完整内容，见[焦点、组字与变宽首帧](../test/select_summary_test.dart)。 |
| 相似候选 | [键盘上方的第 29、30 栋](screenshots/m2-select-nearby-rtl.png) → [失焦后](screenshots/m2-select-nearby-blur.png)。320 宽、1.65 倍字号、RTL 的弹窗探针。单选静态摘要保留相邻候选的区别；重新编辑、复制和读屏仍用全名。 |
| 搜索选择 | [键盘遮挡前](screenshots/m2-select-ime-before.png) → [修正后](screenshots/m2-select-ime-after.png)。在确认框打开选项后弹出键盘，再点清空，不应误选第六项。切到[抽屉内拖动选区](screenshots/m2-select-handle-dragged.png)，拖柄不能关闭列表；点另一个输入框应一次转焦。[定位](../test/select_keyboard_test.dart)和[手柄回归](../test/select_handle_test.dart)。 |
| 单行输入 | [修复前](screenshots/input-before-focused.png) / [修复后](screenshots/input-after-focused.png) / [表单项全页](screenshots/m2-form_item-rtl.png)。比较有无前缀时正文与光标的垂直位置；另试[输入搜索](screenshots/m2-input-wide.png)、[RTL 邮箱草稿](screenshots/m2-input-rtl.png)、[下拉选择](screenshots/m2-select-rtl.png)和[文件菜单](screenshots/m2-popup_menu-rtl.png)。 |
| 表单错误与选区 | [手柄遮字](screenshots/m2-handle-before.png) / [修复后](screenshots/m2-handle-after.png)。比较同一行同一光标位置的水滴下沿与错误首行。放大的截图源自 Android 平台模拟触摸；另见[热区与拖动回归](../test/selection_handle_test.dart)。 |
| 工具提示 | [侧边越界前](screenshots/m2-tooltip-before.png) / [换行和翻转后](screenshots/m2-tooltip-after.png) / [180 宽换轴](screenshots/m2-tooltip-tiny.png)。在[共享工具栏](screenshots/m2-tooltip-share-large.png)上长按，移入提示后按住拖离，再松开。长按不应打开共享，点击才改变权限。[长权限说明](screenshots/m2-tooltip-read-rtl.png)支持拖动，点击「查看链接权限」还可[持续阅读](screenshots/m2-tooltip-details-rtl.png)。[交互测试](test/tooltip_example_test.dart)。 |
| 归档和撤销 | [轻提示与操作条共存](screenshots/m2-archive-toast-large.png) / [警告消息替换操作条](screenshots/m2-warning-large.png)。先归档再点短提示和待办提醒，仍应能撤销；若用警告替换消息，文件状态不应自行回滚。[离页和替换回归](test/feedback_example_test.dart)。 |
| 江南周末游 | [出发偏好](screenshots/m2-tag-wide.png) / [大字窄屏删除后无匹配](screenshots/m2-tag-filtered-rtl.png)。选中两项后其它偏好停用，备选城市至少保留一座；按 Enter 关闭时，下一项应能接续键盘操作。[联动筛选](test/tag_example_test.dart)与[标签键盘回归](../../core_widgets/test/src/base_widgets/basic/tag_test.dart)。 |
| 日期与时间 | [12 月](screenshots/m2-calendar-large.png) → [次年 1 月](screenshots/m2-new-year-large.png)，[选小时](screenshots/m2-clock-large.png) → [选分钟](screenshots/m2-minutes-large.png)。[测试](test/picker_overlays_test.dart)覆盖跨年、禁用项和确认。 |
| 滑块与进度 | [播客片段](screenshots/m2-slider-large.png)支持选段、倍速与音量调节，拖音量只更新相关读数。[文件传输](screenshots/m2-progress-running.png)可以暂停、继续和复位，检查文件时保留上次传输结果。另见[首帧、重建与键盘](test/slider_example_test.dart)、[传输和草稿测试](test/tasks_test.dart)。 |

开发用的拖动重采样对照不混在组件演示里，单独启动：`flutter run -d windows --dart-define=DRAG_COMPARISON=true`。

## 万行表与树：测真实 Release 帧

[独立入口](tool/large_data.dart)仅供 Windows 桌面性能复核，不改主入口和组件 API。关闭用同一输出目录启动的示例后，在本目录的独立 PowerShell 窗口运行。确保窗口内容区至少 900×600 逻辑像素，系统文字倍率 100%，测试期间不要滚动或移动鼠标。每次给出不同的绝对文件名；脚本不覆盖已有 CSV 或 PNG。

```powershell
$dir = Read-Host '已创建的本轮结果目录（绝对路径）'
foreach ($kind in 'table','tree','folders','paths') {
  $env:UI_KIND = $kind
  $env:UI_OUT = Join-Path $dir "$kind.csv"
  flutter run --release -d windows -t tool/large_data.dart
  $frames = if ($kind -in 'folders','paths') { 300 } else { 180 }
  if ($LASTEXITCODE -or (Import-Csv $env:UI_OUT | Where-Object frame).Count -ne $frames) { throw "$kind 采样不完整" }
}
```

每个进程只有一个 10,000 项控件，预热 18 帧。`table` 与 `tree` 依次逐行滚动、在 8 个可见项间切换选择、跨区跳转，各 60 次。树按默认行高 48 换算像素，通过 `tree.scrollState!.jumpTo(offset)` 定位；表用 `scrollTo` 和整体替换 `selectedRowKeys`，不是模拟手指滑动。末帧应从 2943 开始，滚动条可能正在淡出。

`folders` 初始展开 100 个目录，每个含 99 个文件。先在同一进程重复走四遍相同的 60 个跨区目标，再切换第一个目录 60 次。最后应回到 10,000 项。分别比较 `jump1…jump4` 和 `toggle`，不要把折叠和远跳混算。`phase_rss` 是每段最后一个帧尾的进程占用快照。

`paths` 访问 200 条深浅不同的路径，每条含目录和文件共 50 行。前三段各跳 60 次，利用与 200 互质的步长 73 访问不同路径。第四段按与第三段相反的次序回访，第五段在第 0 行和实际最大滚动偏移之间往返，末帧底部应为 9999.dart。它测程序定位，不模拟键盘；键盘首帧由[独立像素测试](test/tree_navigation_test.dart)覆盖。分别查看五段，勿把同一路径的往返当成持续增加新测量数据。

- `command_us` 为同步发起命令的时间；`framework_us` 从调用开始至帧尾回调。两者都**不是**引擎事件分发成本。
- `build_us` 和 `raster_us` 来自 `FrameTiming`；按 Dart 单调时钟的命令起点落入哪一帧构建区间配对。别直接拿当前帧号或前后固定偏移关联，Windows 实测会错位。缺帧时工具退出码 3、留下空字段，不能当成 0 计入。
- `*_rss` 为整个进程的字节数（启动、预热、结束、峰值）；不是 Dart 堆或单组件内存。截图在采样完成后才读回。请交错运行两版本，分别看各阶段中位数与 P95，不把桌面隐藏窗口结果外推到真机。

## 截图复核

在示例目录运行 `flutter test`。默认不写图片，不依赖系统字体。每个示例都用 M2 和 M3 分别在 1240×920 浅色和 360×844 深色 RTL、1.15 倍字号下挂载并卸载，检查构建、布局和延迟异常；总览另测抽屉、返回、主题、消息和菜单开闭。截图供人工复核，不是跨字体的逐像素 golden。

常规 `flutter test` 使用测试字形，适合验证交互和布局，不用它验收字形和图标。要在 Windows 上复现上方的菜单截图，在示例目录单独打开 PowerShell，先构建测试入口，再用 SDK 自带的 `flutter_tester` 离屏绘制。这样不启动桌面窗口，正文使用运行环境的默认字体。模拟 Android 视口只能校验尺寸与布局，真机字形仍需在相应设备复核。

```powershell
$env:UI_CAPTURE_DIR = Read-Host '保存 PNG 的已有目录（绝对路径）'
$engine = Join-Path (Split-Path (Get-Command flutter).Source) 'cache/artifacts/engine/windows-x64'
$bundle = Join-Path $env:TEMP ('ui-capture-' + [guid]::NewGuid())
$entry = 'test/more_button_example_test.dart'
flutter build bundle --debug --no-pub --target-platform=windows-x64 --target="$entry" --asset-dir="$bundle"
if ($LASTEXITCODE) { throw '构建失败' }
$env:FLUTTER_TEST = 'true'
& "$engine/flutter_tester.exe" --disable-vm-service --enable-checked-mode --non-interactive `
  --enable-software-rendering --skia-deterministic-rendering --icu-data-file-path="$engine/icudtl.dat" `
  --packages=../../../.dart_tool/package_config.json --flutter-assets-dir="$bundle" "$bundle/kernel_blob.bin"
```

截图保存在指定目录，`$bundle` 只含本次的临时构建产物，验收后可清理。要导出画廊单页，将 `$entry` 改为 `'test/gallery_test.dart'`，运行前设置 `$env:UI_CASES = '^switch$'`；另设 `$env:UI_STRESS = '1'` 可复核 320×760、深色 RTL、1.5 倍字号。

`UI_CASES` 只筛选 `gallery_test.dart` 中的示例 id，未指定时运行全部。`UI_STRESS=1` 在单页检查中只运行大字档。交互帧由表中各独立测试导出；比较旧输入框的图片来自修复前，不能用修复后版本重新生成。建议在单独的 PowerShell 窗口中执行，关闭窗口后不会影响其他测试进程。
