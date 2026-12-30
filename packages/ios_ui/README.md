# ios_ui

新应用可直接用 [`CupertinoApp`](../../docs/docs/ios_ui/app.md)，已有应用可通过 `ComponentProvider` 安装 `CupertinoComponents`。默认版本是 `.ios18`，不依赖设备系统版本。更新 `version` 即可切换整棵子树的外观，无需替换控件。

| 按钮 | `.ios18` | `.ios26` |
| --- | --- | --- |
| `CupertinoButton` | 无底色的强调色文字 | 中性玻璃胶囊 |
| `CupertinoButton.filled` | 强调色填充、圆角矩形 | 强调色玻璃胶囊 |
| 按下时 | 淡化，松开后恢复 | 亮斑跟随触点，轻微放大并回弹 |

## 常用控件

| 组件 | 用途 |
| --- | --- |
| [`CupertinoNavigationSplitView`、`CupertinoSidebar`、`CupertinoSidebarItem`](../../docs/docs/ios_ui/split_view.md) | 双栏布局、窄屏独立页面栈与按需构建的侧栏 |
| [`CupertinoSelectionStyle`、`CupertinoMagnifier`、`CupertinoTextSelectionToolbar`](../../docs/docs/ios_ui/text_selection.md) | 文本选区、放大镜与可扩展的编辑命令 |
| [`CupertinoColorWell`、`CupertinoColorPicker`](../../docs/docs/ios_ui/color_picker.md) | 确认式色井、内嵌色板、光谱和通道编辑 |
| [`CupertinoPageView`、`CupertinoPageControl`、`PageDriver`](../../docs/docs/ios_ui/pages.md) | 按需构建、页码进度和拖动圆点翻页 |
| [`CupertinoRangeSlider`](../../docs/docs/ios_ui/range_slider.md) | 双端点、交换与延迟提交 |
| [`CupertinoTabs`、`TabItem`](../../docs/docs/ios_ui/tabs.md) | 页内滑选、标题滚动与正文保活 |
| [`CupertinoProgressView`](../../docs/docs/ios_ui/progress.md) | 已知与未知进度、缓冲、环形读数 |
| [`CupertinoLabel`、`CupertinoContentUnavailableView`](../../docs/docs/ios_ui/feedback.md) | 图文标签、可恢复的空状态和无搜索结果 |
| [`CupertinoBanner`、`CupertinoToast`](../../docs/docs/ios_ui/feedback.md) | 带命令的应用内通知和轻提示 |
| [`CupertinoDialogRoute`、`CupertinoModalPopupRoute`、`CupertinoDialogAction`](../../docs/docs/ios_ui/popup_route.md) | 类型化模态结果、自定义操作、键盘与安全区避让 |
| [`CupertinoMenuButton`、`CupertinoMenuAnchor`、`CupertinoMenuItem`](../../docs/docs/ios_ui/menu.md) | 锚定命令、分组、快捷键和多级菜单 |
| [`CupertinoPopover`、`CupertinoPopupSurface`、`CupertinoTooltip`](../../docs/docs/ios_ui/menu.md) | 气泡面板、弹出材质与长按提示 |
| [`CupertinoToolbar`、`CupertinoToolbarItem`](../../docs/docs/ios_ui/toolbar.md) | 分组滑选、窄屏自动收纳 |
| [`CupertinoSwipeActions`、`CupertinoExpansionTile`](../../docs/docs/ios_ui/swipe_actions.md) | 双向滑动、滑选、全滑执行和折叠列表 |
| [`CupertinoListTileChevron`、`CupertinoBadge`、`CupertinoDivider`](../../docs/docs/ios_ui/swipe_actions.md) | 列表箭头、徽章和分隔线 |
| [`CupertinoCalendar`](../../docs/docs/ios_ui/calendar.md) | 翻月、年份定位和不可选日期过滤 |
| [`CupertinoTimePicker`、`CupertinoTimerPicker`](../../docs/docs/ios_ui/time_picker.md) | 12/24 小时制、秒列、范围与时长步长 |
| [`CupertinoMultiPicker`、`CupertinoPickerField`、`CupertinoDatePickerField`、`CupertinoTimePickerField`](../../docs/docs/ios_ui/picker_field.md) | 独立或级联多列、Sheet 草稿和确认提交 |
| [`CupertinoCheckbox`、`CupertinoCheckboxGroup`、`CupertinoRadio`、`CupertinoRadioGroup`](../../docs/docs/ios_ui/choice.md) | 半选、多选数量限制与键盘单选 |
| [`CupertinoStepper`](../../docs/docs/ios_ui/choice.md) | 步长、边界循环、长按连发和跨按钮滑选 |
| [`CupertinoForm`、`CupertinoFormSection`、`CupertinoFormRow`、`CupertinoTextFormFieldRow`](../../docs/docs/ios_ui/form.md) | 可校验的内缩或平面表单，支持模型提交、纠错与重置 |
| [`CupertinoScrollView`、`CupertinoSliverScrollView`、`CupertinoSliverNavigationBar`](../../docs/docs/ios_ui/scroll_view.md) | 可折叠的大标题和吸顶栏，兼容两种滚动视口 |
| [`CupertinoScrollbar`、`CupertinoSliverRefreshControl`](../../docs/docs/ios_ui/scroll_view.md) | 长按加宽拖动、下拉逐段点亮与异步刷新 |
| [`CupertinoApp`、`CupertinoTheme`、`CupertinoColors`](../../docs/docs/ios_ui/app.md) | 切换 iOS 版本、明暗模式、主题与导航器 |
| [`CupertinoPageScaffold`、`CupertinoPageRoute`、`CupertinoPage`](../../docs/docs/ios_ui/app.md) | 安全区、侧滑返回、全屏表单和声明式页面 |
| [`CupertinoTabScaffold`、`CupertinoTabView`、`CupertinoTabController`](../../docs/docs/ios_ui/app.md) | 按需创建并保留独立的标签页导航栈 |
| `CupertinoSwitch` | 点击或横拖切换，异步确认期间显示加载状态 |
| `CupertinoSlider` | 单值调节，支持连续或按步长调节、键盘和读屏操作 |
| `CupertinoSegmentedControl<T>` | 在一组 `ButtonGroupItem<T>` 之间单选，支持逐项禁用 |
| `CupertinoActivityIndicator` | 八段加载指示器，支持暂停、自定义颜色、半径和读屏描述 |
| `CupertinoTextField` | 单行、密码与多行编辑，支持前后缀、长度限制和清除按钮 |
| `CupertinoSearchTextField` | 带放大镜和清除按钮的搜索框，支持键盘确认 |
| `CupertinoNavigationBar` | 居中标题、自动返回或关闭按钮、状态栏安全区 |
| `CupertinoTabBar` | 受控的底部标签栏，支持选中图标和单项禁用 |
| [`CupertinoSheet`、`CupertinoSheetRoute<T>`](../../docs/docs/ios_ui/sheet.md) | 可拖动的半高或全高页面，联动后页缩放，支持列表接力、键盘避让与结果回传 |
| `CupertinoActionSheet` | 通过 `show<T>` 弹出底部操作菜单，选中返回业务值，取消返回 null |
| `CupertinoDatePicker` | 年月日联动，按月末和指定日期范围调整选择 |
| `CupertinoPicker<T>` | 单列定高滚轮，停稳后提交业务值，跳过禁用项 |
| `CupertinoAlertDialog` | 确认或取消，可在关闭前异步检查 |
| `CupertinoContextMenu` | 触屏长按或鼠标右击打开上下文菜单 |
| `CupertinoListSection`、`CupertinoListTile` | 平面或内缩分组，组合标题、说明和独立的行尾操作 |

开关、滑块、分段选择器、输入框和滚轮用 `value` 设置初值，或传 `modelValue` 双向绑定；用 `disabled` 禁止交互。iOS 18 的开关与滑块采用圆形滑钮，iOS 26 改为胶囊形，按住时呈现玻璃效果。切换预设保留当前值。

交互示例：[编辑与搜索](../../docs/docs/ios_ui/fields.md) · [导航与标签](../../docs/docs/ios_ui/navigation.md) · [操作菜单](../../docs/docs/ios_ui/action_sheet.md)。

选择与设置：[日期](../../docs/docs/ios_ui/date_picker.md) · [滚轮](../../docs/docs/ios_ui/picker.md) · [确认框](../../docs/docs/ios_ui/alert_dialog.md) · [长按菜单](../../docs/docs/ios_ui/context_menu.md) · [提醒设置](../../docs/docs/ios_ui/list_section.md)。

[分段选择器](../../docs/docs/ios_ui/controls.md)、[固定页签](../../docs/docs/ios_ui/tabs.md)、[底栏](../../docs/docs/ios_ui/navigation.md)和[分组工具栏](../../docs/docs/ios_ui/toolbar.md)默认开启 `followFinger`。按住移出仍跟随横坐标，松手才提交起手组内的最后一项。可设为 `false` 恢复移出取消。菜单、对话框、步进器、破坏性操作和“更多”仍需实际命中。

日期和普通滚轮在减速时可以立即再次拖动。支持背景着色器的平台使用边缘折射，其余平台使用模糊、局部高光和阴影。高对比度模式保留实色，减少动态效果时避免弹性缩放。

## 运行示例

```dart
import 'package:flutter/widgets.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  runApp(
    WidgetsApp(
      color: const .new(0xffffffff),
      builder: (_, _) => ComponentProvider(
        components: const CupertinoComponents(version: .ios26),
        child: Center(
          child: Row(
            mainAxisSize: .min,
            children: [
              CupertinoButton(onTap: (_) => debugPrint('取消'), child: '取消'),
              const SizedBox(width: 12),
              CupertinoButton.filled(onTap: (_) => debugPrint('保存'), child: '保存'),
            ],
          ),
        ),
      ),
    ),
  );
}
```

已有导航器时，把 `ComponentProvider` 包在 `WidgetsApp.builder` 收到的导航子树外即可。若同时使用 Flutter 自带的同名控件，请给导入添加前缀，如 `import 'package:ios_ui/ios_ui.dart' as ios;`。

- 与 `core_widgets` 的基础按钮共用指针、键盘和读屏行为。`event.onTap` 优先于 `onTap`；用 `disabled: true` 显式禁用，纯图标按钮用 `semanticLabel` 命名。
- `block: true` 占满可用宽度。普通和块级按钮的默认最小高度分别为 44 和 50。通过 `Tokens.button` 设置共享的 `ButtonThemeData`，通过 `ThemeType.primary` 设置强调色，单个按钮的 `style` 最后合并。
- 明暗跟随 `ThemeModeProvider` 或平台。iOS 26 的普通玻璃透出背景色，强调色玻璃保留更浓的着色。在支持 `ImageFilter.shader` 的设备上，默认胶囊使用包内着色器折射背景边缘；其他平台保留模糊、透色和方向性高光。效果由 Flutter 绘制，不调用 UIKit。
- 高对比度模式改用实色，减少动态效果时关闭缩放和跟手光斑，保留按压明暗反馈。

## 维护组件

应用只导入 [`package:ios_ui/ios_ui.dart`](lib/ios_ui.dart)。从下列入口按类名查找实现，新增公开类型时在所属分区的 `index.dart` 用 `show` 列出。

| 入口 | 负责内容 |
| --- | --- |
| [app](lib/src/app/index.dart) | 应用入口、版本预设、系统色与主题 |
| [components](lib/src/components/index.dart) | 基础、数据、反馈、表单、布局与导航控件 |
| [menus](lib/src/menus/index.dart) | 锚定菜单、长按菜单、气泡与提示 |
| [presentation](lib/src/presentation/index.dart) | 页面路由、对话框、操作菜单与 Sheet |

以按钮为例，[index.dart](lib/src/components/basic/button/index.dart) 管参数、状态和事件；[ios18.dart](lib/src/components/basic/button/ios18.dart) 管文字与淡化，[ios26.dart](lib/src/components/basic/button/ios26.dart) 管玻璃与回弹。两个外观文件都是入口的 `part`，不单独导出。

- 只差高度、圆角等尺寸时，在 [skin/ios18.dart](lib/src/components/skin/ios18.dart) 和 [skin/ios26.dart](lib/src/components/skin/ios26.dart) 定义差异，用 [ControlSkin.of(context)](lib/src/components/skin/index.dart) 读取，不复制组件。
- 滑选的命中、越界跟随和松手提交由 [TouchActionScope](../core_widgets/lib/src/cores/touch_action.dart) 处理。[选中底板](lib/src/components/skin/selection/index.dart) 和 [滑钮](lib/src/components/skin/thumb/index.dart) 分别复用各自的几何与动画，不在外观文件中另建手势识别器。
