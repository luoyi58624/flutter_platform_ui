# iOS · 安装与入门

`ios_ui` 通过 `IosVersion` 选择 iOS 18 或 26 的外观，不需要在对应版本的设备上运行。

- 基础交互：[按钮](./button)、[开关、滑块和分段选择器](./controls)、[加载指示器](./activity_indicator)、[区间滑块](./range_slider)。
- 内容与反馈：[任务进度](./progress)、[通知与空状态](./feedback)。
- 输入和表单：[输入框与搜索框](./fields)、[单选、多选与步进器](./choice)、[表单与输入行](./form)、[文本选择](./text_selection)。
- 日期和选择：[日期选择器](./date_picker)、[时钟与计时器](./time_picker)、[月历](./calendar)、[滚轮选择器](./picker)、[确认式字段与级联滚轮](./picker_field)、[取色器](./color_picker)。
- 页面与列表：[应用、主题与页面栈](./app)、[导航栏与底部标签栏](./navigation)、[大标题与下拉刷新](./scroll_view)、[设置列表](./list_section)、[侧滑与折叠](./swipe_actions)、[工具栏](./toolbar)、[页内标签](./tabs)、[分页画廊](./pages)、[分栏导航](./split_view)。
- 弹层与菜单：[模态页面](./sheet)、[确认对话框](./alert_dialog)、[长按上下文菜单](./context_menu)、[底部操作菜单](./action_sheet)、[下拉菜单与气泡](./menu)、[自定义模态路由](./popup_route)。

## 哪些控件默认跟手

手势按实际输入设备区分。手指可以滑动翻页、从屏幕边缘侧滑返回、展开列表操作、下拉关闭面板。鼠标用点击切页或关闭，不用左键模拟这些手势。分段选择器、滑块、日期滚轮和选色板仍可用鼠标拖动。

滑选必须从可用项上按下。这里的“越界”是指同一根手指还没松开，在控件外继续改变横坐标，不是让页面任意位置都能开始滑选。

| 场景 | 移出后松手 |
| --- | --- |
| [固定页签](./tabs)、[底部标签栏](./navigation)、[分段选择器](./controls) | 默认保持跟随，松手只选当前跟到的项，停在禁用项上不提交。切换到可滚动页签时横拖用于滚动。 |
| [工具栏](./toolbar) | 只在按下的组内跟随。按住 Warm 滑到 Grid 上方，只会执行 Cool。更多和破坏性操作须直接命中。 |
| [开关和滑块](./controls)、[区间滑块](./range_slider) | 横拖开始后可在控件外往返，数值限制在轨道范围。开关只在松手时判定。 |
| [普通按钮](./button)、[操作菜单](./action_sheet)、[文本编辑命令](./text_selection) | 移到有效操作之外松手不会执行命令。 |

分段选择器始终跟随。固定页签和底部标签栏分别通过 `Tokens.tabs` 和 `Tokens.bottomTabBar` 中的 `IosTabsThemeData(followFinger: false)` 关闭跟随；分组工具栏直接设置 `followFinger: false`。关闭后需要回到有效项内松手。iOS 18 和 26 的命中规则一致，只有 26 显示按住时抬起的液态玻璃。自定义操作组可用 `TouchActionScope(followAxis: .horizontal, child: group)`；不传轴时保持严格命中。

## 添加依赖

把下面的依赖合并到应用的 `pubspec.yaml`，按实际位置调整 `path`，再执行 `flutter pub get`。示例用 `flutter_hooks` 管理计数。

```yaml
dependencies:
  flutter:
    sdk: flutter
  flutter_hooks: ^0.21.3+1
  core_widgets:
    path: ../packages/core_widgets
  ios_ui:
    path: ../packages/ios_ui
```

## 运行第一个按钮

点两下按钮，计数从 0 变成 2。要独立运行，把 **Full example** 里的源码保存为 `lib/main.dart`，执行 `flutter run`。

<flutter-preview name="iosStart" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/start.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/start.dart#setup [App setup]

<<< @/../lib/examples/ios_ui/start.dart [Full example]

:::

</flutter-preview>

## 安装和切换预设

在 `main()` 中设置 `Components.instance = const IosComponents();`，再用 `App` 包住应用。默认版本是 `.ios18`，在入口指定 `version: .ios26` 即可切换，按钮本身不需要传版本号。

已有应用如果还导入了 Flutter 自带的同名控件，可用 `import 'package:ios_ui/ios_ui.dart' as ios;`，然后写 `ios.Button`、`ios.Switch` 等。

## 查找组件源码

在 `packages/ios_ui/lib/src` 下，`app` 放应用与主题，`components` 放控件，`menus` 放菜单与气泡，`presentation` 放路由和弹层。可在各目录的 `index.dart` 按类名查找组件。

例如 [按钮](./button) 在 `components/basic/button/`，共用参数和事件在 `index.dart`，两套外观分别在 `ios18.dart` 和 `ios26.dart`。只差尺寸或圆角的控件从 `components/skin/` 读取对应版本的值。应用代码仍然只需导入 `package:ios_ui/ios_ui.dart`。

<script setup>
import Directory from '../.vitepress/theme/Directory.vue'
import { ios } from '../.vitepress/catalog'
</script>

<Directory :groups="ios" placeholder="搜索 ios_ui 示例，例如 IosPicker、设置列表、长按菜单" />
