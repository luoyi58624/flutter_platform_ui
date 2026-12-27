# 从无品牌组件到成品库：Material 2 迁移审计

面向设计系统作者。以 event 分支的 [Base 入口](../../../packages/core_widgets/lib/base_widgets.dart) 和 [Material 2 入口](../../../packages/material2_ui/lib/material2_ui.dart) 为准。这里讨论的是谁持有行为、谁决定外观，而不是复制一套 Flutter 控件。

## 迁移边界

- 对照原独立仓库 `material2_ui` 的公共入口，原有 64 个以 M2 开头的公开名称均有对应导出（含主题、图标、扩展和控制器，不是 64 个控件）。逐名对照只能证明没有遗漏名字，不能证明交互等价。
- 原入口原样转导的 RadioGroup、CheckboxGroup、TagGroup、ListGroup 改为 **M2RadioGroup、M2CheckboxGroup、M2TagGroup、M2ListGroup**。原本依赖裸控件的调用方要显式改名，不要把 Base 整包转导回来。表单用 M2Form、M2FormItem，原生表单与品牌表单不是同一套字段协议。
- 本次核对未发现 Base 反向导入品牌库，也未发现 M2 从 `package:core_widgets/src/` 取实现。M2 自己的 `src/core.dart` 是内部聚合入口，不能用作对外出口。
- 迁移范围由原品牌库的能力决定。对 Base 中原库没有品牌版的工具，不应仅为凑齐名称导出基础 Widget。新增品牌版也应只在品牌包内决定外观。
- ComponentProvider 提供子树的根样式、图标、选区和滚动预设，**不根据控件名分派构造器**。即使安装了 M2Components，直接使用核心 Menu 也不会得到 M2 波纹。由 M2Menu 显式传行样式和装饰器。

## 模块地图

路径均相对于 [lib/src/base_widgets](../../../packages/core_widgets/lib/src/base_widgets)。每行的公开类型是供设计系统选用的例子，而非要求全部转导。只有签名、控制器或调用场景确实需要的类型才进入成品库。

| 目录 | 留给基础层的职责 | 成品封装与调用方可能需要的类型 |
| --- | --- | --- |
| basic | Button 统一指针、键盘、读屏；Card 保持内部操作的语义边界；GroupBox 组合标题和正文 | M2Button、M2IconButton、M2Card、M2GroupBox 决定按压、禁用、加载和层次。Badge、Divider、LoadingWidget、Skeleton、Watermark 分别负责角标、分隔、旋转、占位和水印，不直接转导 |
| basic/tag | Tag 值切换与关闭；TagGroup 统一限额和可见值顺序 | M2Tag、M2TagGroup；普通组的值表示选中项，closable 模式表示可见项 |
| foundation、foundation/models | ToggleState 统一布尔交互；LabelModel、Option 定义标签、值、禁用信息 | ToggleState 是内部复用，不导出；面向应用优先用具体的 SelectOption、PickerOption |
| forms、forms/button_group | Switch 切换、异步状态；ButtonGroup 处理选择模式、分段键盘焦点 | M2Switch、M2ButtonGroup；可公开 ButtonGroupSelection、ButtonGroupItem |
| forms/checkbox、forms/radio | 单选/复选与组绑定、数量限制、禁用行为 | M2Checkbox、M2Radio 与各自的 M2 分组；需要组控制时可公开相应状态或作用域 |
| forms/form | [表单](../../../packages/core_widgets/lib/src/base_widgets/forms/form/README.md)负责字段注册、写回、校验、重置和唯一错误槽 | M2Form、M2FormItem 控制标签和错误外观；M2FormState、FormRule、RequiredFormRule、RangeFormRule、FormLabelPosition |
| forms/input | 同一个编辑器处理输入法、选区、焦点、撤销、数值转换和表单绑定 | M2Input、M2Input.textarea、M2InputNumber 添加描边、前后缀和辅助操作；InputState、InputNumberState 用于 GlobalKey |
| forms/picker | 滚轮列、候选值归一、PickerSession 草稿及确认写回；PickerField 是字段基类 | M2Picker、M2DatePicker、M2TimePicker 组合面板；PickerOption、PickerSession、时间和日期字段状态按需公开 |
| forms/select | 单多选、搜索、键盘导航、虚拟列表和弹层开关 | M2Select、M2Select.multi 组合触发器和行；SelectOption、SelectState、SelectTriggerBuilder |
| forms/slider | 刻度映射、轴向拖动、键盘与语义、布局 | M2Slider 负责轨道、滑块、值提示；SliderMark、SliderState、SliderValueLabelDisplay |
| data、data/list_tile | [Preview](../../../packages/core_widgets/lib/src/base_widgets/data/preview.md) 管理缩放、旋转、翻页；ListGroup 管理行间距和前缀槽宽，分隔线不截获点击 | M2ListTile、M2ListGroup；预览如需包装，控制器由页面持有，品牌只加工具栏 |
| data/table | [表格](../../../packages/core_widgets/lib/src/base_widgets/data/table/README.md)负责虚拟视口、固定列、缓存、排序、选择及展开 | M2Table 装配外观；TableController、TableColumn、TableRow、单元格与构建回调可公开，不导出视口实现 |
| data/tree | [树](../../../packages/core_widgets/lib/src/base_widgets/data/tree/README.md)负责可见节点、双轴滚动、选择、展开与焦点 | M2Tree 装配节点；TreeItem、TreeController；不另存展开集合 |
| navigation、navigation/layout | Scaffold 实测栏高并登记底栏，AppBar 管理路由返回与安全区，BottomTabBar 管理选项操作 | M2AppBar、M2BottomTabBar；BottomTabBarItem。消息的底栏避让读取 Base Scaffold 登记值，不能假定第三方脚手架也登记 |
| navigation/tabs | 等分或滚动、键盘切换、正文状态保留 | M2Tabs 绘制选中线和波纹；TabItem 以业务值识别 |
| overlays | ContextMenu、Dropdown、PopupMenu、Tooltip 复用定位/关闭；Notice 管理分组和句柄；PopupBubble、OverlayTransition、遮罩是组合工具 | M2ContextMenu、M2Dropdown、M2PopupMenu、M2Tooltip、M2MoreButton、M2Message、M2Toast；NoticeController、PopupMenuItemsBuilder |
| overlays/menu_bar | 菜单根项、键盘导航、级联关闭与焦点归还 | M2MenuBar 替换行装饰和面板；MenuBarState。Menu、MenuItem 本身属于 Core，不属于 Base |
| overlays/dialog、overlays/drawer | 弹窗路由、结果、异步确认防重入；[抽屉](../../../packages/core_widgets/lib/src/base_widgets/overlays/drawer/README.md)负责拖动、嵌套滚动交接和关闭约束 | M2Dialog、M2DialogConfirm、M2Drawer；DialogActionCallback、DialogActionsState、DrawerScrollMode |

**不要按源码目录猜 import。** `cores.dart` 提供 Div、ComponentProvider、Popup、Menu、FloatingToolbar、Progress 等；`style.dart` 提供 Style、TableStyle、TreeStyle、MenuStyle；`event.dart` 提供 Event、TableEvent、TreeEvent；`foundation.dart` 提供 Shortcut；`widgets.dart` 提供 ModelValue。M2Progress 和 M2FloatingToolbar 直接包装核心能力。事件配置和视觉样式不从 Base 按钮导出。

## 两种封装方法

1. **组合无状态组件。** [M2Button](../../../packages/material2_ui/lib/src/components/basic/button.dart) 在 build 中构造 Button，并把样式、事件、焦点、禁用和语义交给它。装饰器只补反馈，不能额外套一层点击识别器。下面的最小示例仅供另一设计系统作者使用：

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

2. **复用有状态基类。** [M2Input](../../../packages/material2_ui/lib/src/components/form/input.dart) 继承 Input，定制 InputState 的外壳，保留输入法连接和定位选区的编辑器。不要再创建第二个控制器，也不要把外层 GlobalKey 和内层 GlobalKey 绑定到两个组件。若用纯组合，必须明确哪个节点持有可访问的状态。

## 应用验收：只依赖品牌入口

以下片段放在已有 WidgetsApp 的页面内；`model` 由页面 State 长期持有，不在 build 中重建。若同时导入 Flutter 的 TableCell、TableRow 等同名类型，给品牌入口加别名。宿主应启用 `uses-material-design: true`。

```dart
import 'package:flutter/widgets.dart';
import 'package:material2_ui/material2_ui.dart' as m2;

class ProfileForm extends StatefulWidget {
  const ProfileForm({super.key});

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  final model = <String, dynamic>{'name': ''};

  @override
  Widget build(BuildContext context) => m2.ComponentProvider(
    components: const m2.M2Components(),
    child: m2.M2Form(
      model: model,
      rules: const {
        'name': [m2.RequiredFormRule(message: '请输入姓名')],
      },
      child: Builder(
        builder: (context) => Column(
          children: [
            const m2.M2FormItem(prop: 'name', label: '姓名', child: m2.M2Input(clearable: true)),
            m2.M2Button(
              child: '保存',
              onTap: (_) {
                if (m2.M2Form.of(context).validate()) m2.M2Message.show(context, '已保存');
              },
            ),
          ],
        ),
      ),
    ),
  );
}
```

- 表单接管字段时，不同时传入非空 value 或 modelValue；外部主动更新用 setField，避免改了 Map 但没有刷新绑定控件。
- 锚定候选框用 M2Dropdown 保留编辑焦点；命令菜单用 M2PopupMenu 接管焦点；右击或长按用 M2ContextMenu。动态菜单数据在开启和构建时均可能读取，避免在 getMenus 中执行命令。
- [公共入口测试](../../../packages/material2_ui/test/exports_test.dart) 与真实应用示例一起验收：既检查实现类没有被转导，也要检查只导入品牌入口时能构造选项、表格、表单和控制器。禁止通过 `src/` 内部导入掩盖入口遗漏。
- 验证层次：同页渲染裸组件和品牌组件，确认皮肤不串用；指针、键盘、读屏各激活一次，不重复执行；切换亮暗、RTL、窄屏、大字时检查布局，打开浮层后重复检查样式与焦点；最后验证卸载后无残留弹层。
