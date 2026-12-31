# 从无品牌组件到成品库：Material 2 迁移审计

面向设计系统作者。以 event 分支的 [Base 入口](../../../packages/core_widgets/lib/base_widgets.dart) 和 [Material 2 入口](../../../packages/android_ui/lib/android_ui.dart) 为准。这里讨论的是谁持有行为、谁决定外观，而不是复制一套 Flutter 控件。

## 迁移边界

- 对照原独立仓库 `android_ui` 的公共入口，原有 64 个以 M2 开头的公开名称均有对应导出（含主题、图标、扩展和控制器，不是 64 个控件）。逐名对照只能证明没有遗漏名字，不能证明交互等价。
- 原入口原样转导的 RadioGroup、CheckboxGroup、TagGroup、ListGroup 改为 **AndroidRadioGroup、AndroidCheckboxGroup、AndroidTagGroup、AndroidListGroup**。原本依赖裸控件的调用方要显式改名，不要把 Base 整包转导回来。表单用 AndroidForm、AndroidFormItem，原生表单与品牌表单不是同一套字段协议。
- 本次核对未发现 Base 反向导入品牌库，也未发现 M2 从 `package:core_widgets/src/` 取实现。M2 自己的 `src/core.dart` 是内部聚合入口，不能用作对外出口。
- 迁移范围由原品牌库的能力决定。对 Base 中原库没有品牌版的工具，不应仅为凑齐名称导出基础 Widget。新增品牌版也应只在品牌包内决定外观。
- ComponentProvider 在应用入口提供根样式、图标、选区和滚动预设；局部样式用祖先 Div 的 [公共 token](../../../packages/android_ui/README.md#共用基础组件主题)，**不根据控件名分派构造器**。即使安装了 AndroidComponents，直接使用核心 Menu 也不会得到 M2 波纹。由 AndroidMenu 显式传行样式和装饰器。

## 模块地图

路径均相对于 [lib/src/base_widgets](../../../packages/core_widgets/lib/src/base_widgets)。每行的公开类型是供设计系统选用的例子，而非要求全部转导。只有签名、控制器或调用场景确实需要的类型才进入成品库。

| 目录 | 留给基础层的职责 | 成品封装与调用方可能需要的类型 |
| --- | --- | --- |
| basic | Button 统一指针、键盘、读屏；Card 保持内部操作的语义边界；GroupBox 组合标题和正文 | AndroidButton、AndroidIconButton、AndroidCard、AndroidGroupBox 决定按压、禁用、加载和层次。Badge、Divider、LoadingWidget、Skeleton、Watermark 分别负责角标、分隔、旋转、占位和水印，不直接转导 |
| basic/tag | Tag 值切换与关闭；TagGroup 统一限额和可见值顺序 | AndroidTag、AndroidTagGroup；普通组的值表示选中项，closable 模式表示可见项 |
| foundation、foundation/models | ToggleState 统一布尔交互；LabelModel、Option 定义标签、值、禁用信息 | ToggleState 是内部复用，不导出；面向应用优先用具体的 SelectOption、PickerOption |
| forms、forms/button_group | Switch 切换、异步状态；ButtonGroup 处理选择模式、分段键盘焦点 | AndroidSwitch、AndroidButtonGroup；可公开 ButtonGroupSelection、ButtonGroupItem |
| forms/checkbox、forms/radio | 单选/复选与组绑定、数量限制、禁用行为 | AndroidCheckbox、AndroidRadio 与各自的 M2 分组；需要组控制时可公开相应状态或作用域 |
| forms/form | [表单](../../../packages/core_widgets/lib/src/base_widgets/forms/form/README.md)负责字段注册、写回、校验、重置和唯一错误槽 | AndroidForm 复用基础 Form，AndroidFormItem 控制标签和错误外观；AndroidFormState、FormRule、RequiredFormRule、RangeFormRule、FormLabelPosition |
| forms/input | 同一个编辑器处理输入法、选区、焦点、撤销、数值转换和表单绑定 | AndroidInput、AndroidInput.textarea、AndroidInputNumber 添加描边、前后缀和辅助操作；InputState、InputNumberState 用于 GlobalKey |
| forms/picker | 滚轮列、Calendar 翻页和键盘导航、候选值归一、PickerSession 草稿及确认写回；PickerField 是字段基类 | AndroidPicker、AndroidDatePicker、AndroidTimePicker 组合面板；PickerOption、PickerSession、时间和日期字段状态按需公开 |
| forms/select | 单多选、搜索、键盘导航、虚拟列表和弹层开关 | AndroidSelect、AndroidSelect.multi 组合触发器和行；SelectOption、SelectState、SelectTriggerBuilder |
| forms/slider | 刻度映射、轴向拖动、键盘与语义、布局 | AndroidSlider 是 Slider 的别名，Tokens.slider 配置轨道、滑块、值提示；SliderMark、SliderState、SliderValueLabelDisplay |
| data、data/list_tile | [Preview](../../../packages/core_widgets/lib/src/base_widgets/data/preview.md) 管理缩放、旋转、翻页；ListGroup 管理行间距和前缀槽宽，分隔线不截获点击 | AndroidListTile、AndroidListGroup；预览如需包装，控制器由页面持有，品牌只加工具栏 |
| data/table | [表格](../../../packages/core_widgets/lib/src/base_widgets/data/table/README.md)负责虚拟视口、固定列、缓存、排序、选择及展开 | AndroidTable 装配外观；TableController、TableColumn、TableRow、单元格与构建回调可公开，不导出视口实现 |
| data/tree | [树](../../../packages/core_widgets/lib/src/base_widgets/data/tree/README.md)负责可见节点、双轴滚动、选择、展开与焦点 | AndroidTree 装配节点；TreeItem、TreeController；不另存展开集合 |
| navigation、navigation/layout | Scaffold 实测栏高并登记底栏，AppBar 管理路由返回与安全区，BottomTabBar 管理选项操作 | AndroidAppBar、AndroidBottomTabBar；BottomTabBarItem。消息的底栏避让读取 Base Scaffold 登记值，不能假定第三方脚手架也登记 |
| navigation/tabs | 等分或滚动、键盘切换、正文状态保留 | AndroidTabs 绘制选中线和波纹；TabItem 以业务值识别 |
| overlays | ContextMenu、Dropdown、PopupMenu、Tooltip 复用定位/关闭；Notice 管理分组和句柄；PopupBubble、OverlayTransition、遮罩是组合工具 | AndroidContextMenu、AndroidDropdown、AndroidPopupMenu、AndroidTooltip、AndroidMoreButton、AndroidMessage、AndroidToast；NoticeController、PopupMenuItemsBuilder |
| overlays/menu_bar | 菜单根项、键盘导航、级联关闭与焦点归还 | AndroidMenuBar 替换行装饰和面板；MenuBarState。Menu、MenuItem 本身属于 Core，不属于 Base |
| overlays/dialog、overlays/drawer | 弹窗路由、标题与正文滚动、焦点避让、结果、异步确认防重入；[抽屉](../../../packages/core_widgets/lib/src/base_widgets/overlays/drawer/README.md)负责拖动、嵌套滚动交接和关闭约束 | AndroidDialog、AndroidDialogConfirm、AndroidDrawer；DialogActionCallback、DialogActionsState、DrawerScrollMode |

**不要按源码目录猜 import。** `cores.dart` 提供 Div、ComponentProvider、Popup、Menu、FloatingToolbar、Progress 等；`style.dart` 提供 Style、TableStyle、TreeStyle、MenuStyle；`event.dart` 提供 Event、TableEvent、TreeEvent；`foundation.dart` 提供 Shortcut；`widgets.dart` 提供 ModelValue。AndroidProgress 和 AndroidFloatingToolbar 直接包装核心能力。事件配置和视觉样式不从 Base 按钮导出。

## 两种封装方法

1. **组合无状态组件。** [AndroidButton](../../../packages/android_ui/lib/src/components/basic/button/index.dart) 在 build 中构造 Button，并把样式、事件、焦点、禁用和语义交给它。装饰器只补反馈，不能额外套一层点击识别器。下面的最小示例仅供另一设计系统作者使用：

```dart
import 'package:core_widgets/base_widgets.dart' as base show Button;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

class BrandButton extends StatelessWidget {
  const BrandButton({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => base.Button(
    semanticLabel: label,
    disabled: onPressed == null,
    onTap: onPressed == null ? null : (_) => onPressed!(),
    style: const Style(minHeight: 48, padding: EdgeInsets.symmetric(horizontal: 16)),
    child: label,
  );
}
```

2. **复用有状态基类。** [AndroidInput](../../../packages/android_ui/lib/src/components/form/input/index.dart) 继承 Input，定制 InputState 的外壳，保留输入法连接和定位选区的编辑器。不要再创建第二个控制器，也不要把外层 GlobalKey 和内层 GlobalKey 绑定到两个组件。若用纯组合，必须明确哪个节点持有可访问的状态。

## 按钮波纹：哪些是使用场景，哪些是实现选择

**普通按钮只调用一次 [`.withRipple()`](../../../packages/android_ui/lib/src/commons/ripple/index.dart)。** 外层 `Div` 监听冒泡事件，`Stack` 第一层直接挂载原视图，第二层只绘制反馈，不接收点击。扩展读取已生效的字色、圆角和路径，不复制按钮，也不改写它的裁剪、事件、焦点或语义。[回归测试](../../../packages/android_ui/test/android_button_test.dart)检查的是同一个实例。

M2 按钮默认按文字色叠加 4% 悬停和 25% 波纹。扩展默认跟随 `AndroidComponents.version`，调用方也可以[只切换波纹或覆盖反馈色](../../docs/android_ui/basics.md#ripple)。只开放 `Style` 的表格行、树行和输入框用同一扩展的 `feedback` 生成状态色，不为编辑或拖动新增点击手势。

| 操作 | 实际要解决的问题 | 由谁处理 |
| --- | --- | --- |
| [按住按钮外的灰边](../../docs/android_ui/basics.md#tap-area) | 确认框需要 48 高的热区，但波纹只能铺满中间 36 高的按钮。只加高按钮，外观也会变高。 | [按钮](../../../packages/android_ui/lib/src/components/basic/button/index.dart)在指定 `minTapHeight` 时分开接收输入和裁剪的区域。[边缘像素测试](../../../packages/android_ui/test/button_press_test.dart#L47)从中心下方 23 处按下。 |
| 点击后立刻进入加载 | 进度环和手指刚触发的波纹同时存在。如果让波纹盖在环上，环也被染色。 | 按钮让原文案占位，把进度环居中叠在波纹上方，加载时单独指定余波色。[点击回归](../../../packages/android_ui/test/button_contrast_test.dart#L102)对照 400 ms 仍有波纹和 560 ms 已消退两帧。 |
| 鼠标先悬停再按住菜单项 | 直接叠同样强度的波纹，鼠标按住会比直接触摸更深。 | [AndroidRowInk](../../../packages/android_ui/lib/src/commons/row_ink.dart)将扣除现有底色后的波纹强度传给 `.withRipple()`。[像素测试](../../../packages/android_ui/test/menu_surface_test.dart#L157)比较两种输入。 |
| 按住筛选标签再松开，出现勾号 | 标签变宽，按下时记录的圆心和半径不再匹配新尺寸。 | [标签](../../../packages/android_ui/lib/src/components/data/tag/index.dart)通过 `.withRipple(controller: …)` 接收外层按压；扩展按新边界[重算同一圈的位置和直径](../../../packages/android_ui/test/tag_test.dart#L99)。 |

### 设计参考与迁移时的问题

旧项目的按钮外观最初参考 Android Material Components 1.12.0（`el@99b23fa0` 的 `MATERIAL2.md`），波纹时序按 Vuetify 逐帧对照（`el@c2727b49`）。`el@e30d9dc0` 的扩展已经能从触点扩散、沿圆角裁剪、跟随标签变宽和滑块移动。后续 `el@c0507922` 让禁用前的波纹自然淡出，`el@236d1b46` 分开释放交叠按压。到独立包 `el_platform_ui@a216dbb`，按钮仍然只调用 `.withRipple()`。

迁移时新增的 `protect` 和 `AndroidRippleFace` 来自本项目的两项对比度检查，并非上述设计参考要求的结构：

- **文字与描边按钮**：[暗色主题下的最低对比度曾为 2.37:1](./quality-pass.md#L19)。文字和波纹同色，按住时底色更接近字色。为达到当时自定的 4.5:1 目标，`37707fab` 用 `protect` 排除显式颜色和交互样式，对其余按钮预估 4% 悬停和 8% 波纹的叠色，必要时改字色。实心按钮另用亮度阈值选黑白，导致部分 `success` 按钮显示黑字。`da25d96b` 已移除这套按钮取色干预，恢复实心语义按钮按 `bgColor.isDark` 选字色、文字和描边按钮沿用语义色。
- **点击后立即加载**：[暗色示例在点击后 400 ms 的环与底色对比度从 2.49:1 变为 4.04:1](./quality-pass.md#L40)。当时同时改了禁用底色的切换时机和余波的绘制顺序。这个记录不能单独归功于 `AndroidRippleFace`，也不是对旧扩展的对照测试。

### 历史对照：只改绘制顺序有用吗？

以 `da25d96b` 的[点击加载测试](../../../packages/android_ui/test/button_contrast_test.dart#L70)为准，固定按钮样式、底色、环色和切换时机。点击后 400 ms 取环上最实的像素与环中心底色计算对比度。前三列都用 `Button(...).withRipple()`，分别传原内容、加载时设 `Positioned.relative(zIndex: 1)` 的内容、带 `AndroidRippleFace(waveColor: busy?.wave)` 的内容。

| 暗色卡片上的按钮 | 默认扩展 | 只让环在上方 | 环在上方并调整余波色 | 当时的 AndroidButton |
| --- | ---: | ---: | ---: | ---: |
| 实心 | 2.49:1 | 4.04:1 | 4.04:1 | 4.04:1 |
| 文字 | 2.72:1 | 2.70:1 | 4.16:1 | 4.16:1 |

[实心按钮对照图](../../docs/android_ui/basics.md#ripple)来自前两列。实心按钮只调层级就够了；这颗文字按钮还要调整余波色。最后两列的实心和文字按钮截图分别完全一致。这个对照验证的是图层和颜色，不是旧版与新版的性能或视觉排名。

### 为什么曾经改成 builder，后来又移除

- **重复构造的来源**：`37707fab` 先写 `Button(...).withRipple()`，扩展里又为 `view is Button` 构造一次 `Button`。这是迁移引入的重复构造，不是原扩展的限制，也不是两次点击。`8d17d9a8` 又把确认框的热区布局放进了这个分支。
- **后续优化**：`67a93dd6` 改为先装饰事件和内容，再通过 builder 构造一次按钮。波纹出现、淡出和移除时只更新内容层。[回归](../../../packages/android_ui/test/android_button_test.dart)验证了按钮实例不变，没有比较原扩展和 builder 的耗时。这不是普通按钮新增的视觉能力。
- **现在的实现**：移除 `AndroidRippleFace` 和按钮构造回调。扩展不判断组件类型，悬停、按压和淡出都不会再次构造目标按钮。

## 应用验收：只依赖品牌入口

在 `WidgetsApp.builder` 中安装一次 `m2.ComponentProvider(components: const m2.AndroidComponents(), child: navigator!)`。下面是页面内容；`model` 由页面 State 长期持有，不在 build 中重建。若同时导入 Flutter 的 TableCell、TableRow 等同名类型，给品牌入口加别名。宿主应启用 `uses-material-design: true`。

```dart
import 'package:flutter/widgets.dart';
import 'package:android_ui/android_ui.dart' as m2;

class ProfileForm extends StatefulWidget {
  const ProfileForm({super.key});

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  final model = <String, dynamic>{'name': ''};

  @override
  Widget build(BuildContext context) => m2.AndroidForm(
    model: model,
    rules: const {
      'name': [m2.RequiredFormRule(message: '请输入姓名')],
    },
    child: Builder(
      builder: (context) => Column(
        children: [
          const m2.AndroidFormItem(prop: 'name', label: '姓名', child: m2.AndroidInput(clearable: true)),
          m2.AndroidButton(
            child: '保存',
            onTap: (_) {
              if (m2.AndroidForm.of(context).validate()) m2.AndroidMessage.show(context, '已保存');
            },
          ),
        ],
      ),
    ),
  );
}
```

- 表单接管字段时，不同时传入非空 value 或 modelValue；外部主动更新用 setField，避免改了 Map 但没有刷新绑定控件。
- 锚定候选框用 AndroidDropdown 保留编辑焦点；命令菜单用 AndroidPopupMenu 接管焦点；右击或长按用 AndroidContextMenu。动态菜单数据在开启和构建时均可能读取，避免在 getMenus 中执行命令。
- [公共入口测试](../../../packages/android_ui/test/exports_test.dart) 与真实应用示例一起验收：既检查实现类没有被转导，也要检查只导入品牌入口时能构造选项、表格、表单和控制器。禁止通过 `src/` 内部导入掩盖入口遗漏。
- 验证层次：同页渲染裸组件和品牌组件，确认皮肤不串用；指针、键盘、读屏各激活一次，不重复执行；切换亮暗、RTL、窄屏、大字时检查布局，打开浮层后重复检查样式与焦点；最后验证卸载后无残留弹层。
