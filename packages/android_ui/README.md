# android_ui

从 `package:android_ui/android_ui.dart` 导入 Android 组件。安装 `AndroidComponents` 后直接使用 **AndroidButton、AndroidInput**，不用在预设里注册控件构造器。

在应用入口用 `AndroidComponents(version: .m3)` 启用 Material 3。省略 `version` 时仍使用 Material 2。两版共享组件类、控制器和业务值，运行中切换不必替换页面。

以 [AndroidButton](lib/src/components/basic/button/index.dart) 为例，参数、交互与波纹共用一个入口，[m2.dart](lib/src/components/basic/button/m2.dart) 和 [m3.dart](lib/src/components/basic/button/m3.dart) 分别定义两种外观。应用不需要直接导入内部文件。

[34 个交互示例与截图](example/README.md) · [只用公开入口的实测](test/public_api_test.dart) · [基础层职责与迁移对照](../../docs/plans/ui-packages/material2-base-audit.md)

```dart
import 'package:core_widgets/flutter_widgets.dart';
import 'package:android_ui/android_ui.dart';

void main() {
  var city = '';
  runApp(WidgetsApp(
    color: const .new(0xff6750a4),
    // 日期、时间等弹层跟随应用语言；不必再导入别的组件库。
    supportedLocales: const [.new('zh', 'CN')],
    localizationsDelegates: AndroidComponents.localizationsDelegates,
    builder: (_, _) => ComponentProvider(
      components: const AndroidComponents(version: .m3),
      child: Center(
        child: SizedBox(
          width: 280,
          child: Column(mainAxisSize: .min, children: [
            AndroidInput(placeholder: '城市', clearable: true, onChanged: (v) => city = v),
            AndroidButton(type: .primary, child: '保存', onTap: (_) => debugPrint(city)),
          ]),
        ),
      ),
    ),
  ));
}
```

含弹层的页面要保留 Navigator 和 Overlay。已有应用可在 `WidgetsApp.builder` 中返回 `ComponentProvider(components: const AndroidComponents(), child: child!)`，不要丢弃传入的导航子树。完整写法见[画廊入口](example/lib/main.dart)。在宿主 pubspec 中开启 `flutter: uses-material-design: true` 以打包图标字体。

## 切换 M2 / M3

只更新应用根部 `ComponentProvider` 的 `components`，不要给 Navigator 或页面加版本 Key。试着在[画廊](example/lib/main.dart)录入项目名称，再切换版本；或者直接运行[带表单的版本对照](../../docs/lib/examples/android_ui/versions.dart)。

| 组件 | 默认 M2 | M3 |
| --- | --- | --- |
| AndroidButton | 36 高、6 圆角 | 40 高、20 圆角；默认浮起，指定 `type` 实心填充，`.flat` 色调填充，另有 `.outline` 和 `.text` |
| AndroidInput、AndroidSelect | 默认描边，44 高 | 默认填充，56 高，`themeData: .new(filled: false)` 可切回描边 |
| AndroidSwitch | 细轨道，固定大小的圆形滑块 | 52 × 32 轨道，滑块直径关闭 16、开启 24、按住 28 |
| 顶栏 / 底部导航 | 56 / 56 | 64 / 80，底部选中图标使用 64 × 32 指示器 |
| 卡片 / 弹窗 | 卡面加投影 | 低层和高层表面，圆角分别为 12 / 28 |
| 工具提示 | 最小高度 32，宽度不超过 280 | [纯文本提示](https://github.com/androidx/androidx/blob/androidx-main/compose/material3/material3/src/commonMain/kotlin/androidx/compose/material3/Tooltip.kt)最小 40 × 24、最大宽度 200，滑块数值提示共用反色底 |
| `withRipple()` | 纯色扩散，悬停 4%，波纹 25% | 颗粒扩散，悬停 8%，波纹底色 10% |

[M2](lib/src/app/m2.dart) 和 [M3](lib/src/app/m3.dart) 各自提供浅色和深色预设，不读取系统壁纸。M3 参考 [Android 官方说明中的颜色角色、形状与层级](https://developer.android.com/develop/ui/compose/designsystems/material3)。`success`、`info`、`warning` 等扩展语义色，以及表格、树等控件沿用本项目 API，不是 Android 原生控件的封装。

## 单独切换波纹

`AndroidButton` 等控件已自带波纹。给基础 `Button` 或 `Div` 添加反馈时，只调用一次 [`.withRipple()`](lib/src/commons/ripple/index.dart)：

```dart
final themed = button.withRipple();                // 跟随 AndroidComponents.version
final solid = button.withRipple(version: .m2);     // 只用 M2 波纹，保留按钮外观
final patterned = button.withRipple(version: .m3); // 只用 M3 波纹
```

任选一种，把返回的视图放进布局。版本在按下时确定，切换版本不影响正在播放的波纹。两版都默认取当前文字色，显式传入的 `color`、`opacity`、`hoverColor`、`hoverOpacity` 优先。不需要再套一层 `ComponentProvider`。

[M2](lib/src/commons/ripple/m2.dart) 保留原来的纯色圆扩散。[M3](lib/src/commons/ripple/m3.dart) 移植 Android SDK 36.1 的 [RippleAnimationSession](https://github.com/aosp-mirror/platform_frameworks_base/blob/main/graphics/java/android/graphics/drawable/RippleAnimationSession.java) 和 [RippleShader](https://github.com/aosp-mirror/platform_frameworks_base/blob/main/graphics/java/android/graphics/drawable/RippleShader.java)，不是 Flutter Material 的 `InkSparkle`。入场 450 ms，按住停在半程，释放后 375 ms 淡出。短按也会先完成入场。

[按住对比两版效果](example/README.md#ripple) · [Android 原生参考帧及采集方法](test/fixtures/README.md) · [逐帧回归测试](test/ripple_test.dart)

## 共用基础组件主题

应用入口安装一次 `AndroidComponents`。应用级调整传给 `ComponentProvider.style`，只改一块界面就用祖先 `Div.style.vars`，只改单个控件就传它的 `style`。不要为局部配色再套一层 `ComponentProvider`，它替换预设，不合并祖先预设。

```dart
const Div(
  style: .new(vars: {
    Tokens.button: ButtonThemeData(bgColor: .new(0xffeeeeee), rounded: 8),
    Tokens.input: InputThemeData(filled: true),
    Tokens.slider: SliderThemeData(height: 56),
  }),
  child: Column(mainAxisSize: .min, children: [
    AndroidInput(placeholder: '填充输入框'),
    AndroidInput(placeholder: '仅这一项用描边', themeData: .new(filled: false)),
    AndroidSlider<double>(value: 30),
    AndroidButton(child: '保存'),
  ]),
)
```

- 主题按字段合并，未设置的值继续继承。组件读取**祖先**的 token，当前组件自己声明的 `style.vars` 留给后代。按钮组直接使用 `Tokens.button`，数字框、下拉、日期和时间字段共用 `Tokens.input`。
- 迁移旧主题时，把组件类名键改为 [Tokens 中对应的键](../core_widgets/lib/src/cores/component/token.dart)。输入框、滑块、开关、标签、表单项、滚轮、分组框、顶栏、表格、树和提示的主题类型去掉 `M2` 前缀。例如 `Tokens.switchControl: SwitchThemeData(...)`。
- 对话框、抽屉、消息和轻提示分别用 `Tokens.dialog`、`Tokens.drawer`、`Tokens.message`、`Tokens.toast` 对应的 `Style`。轻提示位置用 `Tokens.toastAlignment` 或 `AndroidToast.show(alignment: ...)`。菜单面板与菜单行共用 `Tokens.menu: MenuStyle(style: ..., itemStyle: ...)`，菜单栏根项用 `Tokens.menuBarItem`。
- `AndroidSlider` 是基础 `Slider` 的别名。原来的 `controlKey` 改传 `key`，读写同一个 `SliderState`。可运行的共享与覆盖示例见[主题测试](test/shared_themes_test.dart)。

## 使用哪些类型

- 页面布局：从 `package:core_widgets/base_widgets.dart` 导入 `Scaffold`，搭配 `AndroidAppBar`、`AndroidTabs`、`AndroidBottomTabBar`。页面默认使用 `AndroidComponents` 提供的明暗底色并避让剩余安全区。
- [标签页](example/lib/src/examples/tabs.dart)：`AndroidTabs` 和 `package:core_widgets/widgets.dart` 的 `PageView` 共用 `controller: pages`（一个 `PageDriver`）即可双向联动。标题可用 `equalWidth: false` 按内容取宽，`centerActive: true` 激活时居中，`showArrows: true` 溢出时显示滚动箭头。普通正文直接放入 `TabItem.child`，无需控制器。
- 操作与卡片：AndroidButton、AndroidButtonGroup、AndroidIconButton、AndroidCard。按钮的禁用、焦点、键盘和读屏继续由基础控件处理。
- 按钮加载时仍保留原有尺寸和读屏名称。默认进度环沿用禁用图标色，叠在实际卡面上不足 3:1 时才调整；显式的 `style.iconColor`、`style.onDisabled.iconColor` 优先。普通禁用文字及图标不变。
- `AndroidRadioGroup<T>` 中用 `AndroidRadio<T>(value: ..., label: ...)`，或直接用同类型标签作值。Tab 进入已选项（不可用时进入首个可遍历项），方向键按布局顺序循环改选，空格激活。可取消组设 `required: false`；组外的独立开关用 `AndroidRadio<bool>.toggle`。见[对话框示例](example/lib/src/examples/dialog.dart)。
- 表单：AndroidForm、AndroidFormItem、AndroidInput、AndroidInput.textarea、AndroidInputNumber、AndroidSelect / AndroidSelect.multi、AndroidPicker、AndroidDatePicker、AndroidTimePicker、AndroidSlider、AndroidRadio、AndroidCheckbox、AndroidSwitch / AndroidSwitch.tile。
- 分组和数据：原来使用裸分组的地方改用 AndroidCheckboxGroup、AndroidRadioGroup、AndroidTagGroup、AndroidListGroup。选项、列、节点等沿用 SelectOption、TableColumn、TreeItem 等模型。
- [列表行](example/lib/src/examples/list_tile.dart)：`AndroidListTile` 的单行、双行最小高度分别为 56、72。默认前缀给图标和头像预留 40，标题从起边 72 开始；没有前缀时从 16 开始。要让空前缀行也对齐，给 `AndroidListGroup` 设置 `leadingWidth: 40`。默认带前缀的[缩进分隔线](example/lib/src/examples/list_settings.dart)用 `AndroidListTile.titleInset`，自定义宽度或间距时按实际留白调整。
- 行尾直接传时间、数量等短文本即可，超长会单行省略。独立操作传 `AndroidIconButton` 或 `AndroidSwitch`，不会再次激活整行；整行控制同一个开关用 `AndroidSwitch.tile`。
- `AndroidTree` 默认文本过长时，鼠标[停在文件名上](example/screenshots/m2-tree-preview-hover.png)或用键盘定位（[浅色](example/screenshots/m2-tree-preview-wide.png)、[暗色 RTL](example/screenshots/m2-tree-preview-end.png)），停留半秒即可查看全名。鼠标移出或树持焦时按 Escape 收起，点击相邻文件仍然有效。自定义内容不自动添加提示。
- 命令：AndroidMenu 和 AndroidMenuBar 用 `items`；AndroidPopupMenu 和 AndroidContextMenu 用 `menus` 或 `getMenus`。都接受 MenuItem，使用 `children` 声明级联；快捷键只在菜单焦点范围执行。
- 亮色下，已有投影的卡片和浮层不再叠加装饰性外框。暗色下可用细边区分相近的底色。参见[搜索下拉面板](example/lib/src/examples/dropdown.dart)，输入框的焦点线与候选面板的外框分别处理。
- [命令菜单](example/lib/src/examples/menu.dart)默认最小宽度 196，长标题、快捷键和大字可撑宽，最终受视口限制。可像[文件操作](example/lib/src/examples/popup_menu.dart)一样用 `MenuStyle(style: .new(minWidth: 168))` 调整。窄屏先隐藏快捷键提示，再收紧图标槽；组合键仍可用。默认暗色面板随海拔提亮，显式指定底色不再叠加。自定义菜单中的 `AndroidListTile` 最小高度为 48，副标题和大字仍可撑高。
- 浮层与反馈：AndroidDropdown、AndroidFloatingToolbar、AndroidDialog、AndroidDrawer、AndroidTooltip、AndroidToast、AndroidMessage。完整名称以[公开入口](lib/android_ui.dart)为准。
- `AndroidDialogConfirm` 在[横屏键盘上方](example/screenshots/m2-dialog-compact-landscape.png)优先保留输入与按钮热区。两行操作放不下时，可以在操作区滚动，也可用 Tab 或 Shift+Tab [显露当前操作](example/screenshots/m2-dialog-scroll-confirm.png)。

## 顶栏更多菜单

放进 `AndroidAppBar.actions`。省略 `selected` 表示普通命令；传入布尔值则在行尾显示已选或未选框。勾选状态由调用方维护，点文字、点框和键盘确认都执行同一个回调，随后关闭菜单。已有业务后缀或子菜单箭头时不重复添加框。

```dart
AndroidMoreButton(
  menus: [
    for (final name in ['M2 UI', 'Material UI'])
      AndroidMenuItem(
        title: name,
        selected: current == name,
        onPressed: () => setState(() => current = name),
      ),
  ],
)
```

见[可运行的两套按钮样式对照](example/lib/src/examples/more_button.dart)和[实际展开效果](example/screenshots/m2-more.png)。自定义面板仍用 `builder`，不要与 `menus` 同时传入。顶栏菜单默认使用卡片色，标题沿用宿主排版，不指定字族。

## 表单提交

保存按钮直接调用 `AndroidForm.of(context).submit()` 或 `formKey.currentState!.submit()`，返回 true 再读取模型。显式提交会按编辑器规则确认输入法候选、拦截单独的负号等数字残稿，失败时显示出错字段。无需在每个输入框挂 Key，也不要先主动失焦让数字被舍入。仅检查已写回模型的值用 `validate()`。参见[报名](example/lib/src/examples/form.dart)、[带独立草稿的编辑弹窗](example/lib/src/examples/table.dart)和[基础表单契约](../core_widgets/lib/src/base_widgets/forms/form/README.md)。

## 提示与消息

- 图标按钮用 `AndroidIconButton(tooltip: ...)`；需要箭头、方向或长说明时用 `AndroidTooltip` 包裹目标。默认横向纯文本提示在可用宽度内换行，极窄时改到上方或下方。自定义面板、指定宽度的内容仍按调用方配置布局。
- `AndroidToast.show(context, text)` 不接收操作；要带撤销按钮用 `AndroidMessage.show(context, widget)`。两者只替换各自类型，默认底部轻提示给消息、键盘和底栏留空间。若常驻通知只对当前页面有效，保留返回的句柄并在页面 `dispose` 中调用 `close()`，离场结束可等待 `closed`。[归档示例](example/lib/src/examples/feedback.dart)。

## 预设与选区

- 在应用入口用 `ComponentProvider` 安装 `const AndroidComponents()`。默认样式来自 `AndroidComponents.style`，应用级覆盖写在 `ComponentProvider.style`。
- 自定义应用图标时，继承 `AndroidComponents` 并覆写 `icons`，在入口安装这份预设。只改局部变量用 `Div.style.vars`。重新挂载 `ComponentProvider` 会替换整套预设，不会与祖先的 `components` 合并。
- `AndroidSwitch.tile(title: '接收通知', subtitle: '关闭后保留偏好', modelValue: notifications)` 将整行作为一个开关。标题、说明和滑块共用焦点与读屏操作；只有滑块区接受横拖。若同一行还需要独立按钮，使用 `AndroidListTile` 和单独的 `AndroidSwitch`，不要在整行开关上再包点击事件。
- `AndroidComponents.selectionStyle` 默认使用 `AndroidSelectionStyle`。右键菜单、手柄定位和放大镜沿用核心；浮动工具栏追加分享、打开链接和系统文本处理。表单错误显示在正文下方时，默认水滴绕尖端收小，不移动原有拖动区域，也不改变 iOS 选区杆或自定义手柄。`AndroidSelectionMenus.items(context, state)` 提供同步命令，`toolbarWith(state, builder: ...)` 保留工具条本地化、系统动作和定位。也可以直接返回自己的 Widget，见[选区协议](../core_widgets/lib/src/cores/selection/README.md#定制文档与编辑器的选区浮层)。
- 定制句柄时，覆写选区样式的 `handleBuilder`，也可以直接复用 `buildAndroidHandle` 或 `buildIosHandle`。定制放大镜时，覆写 `magnifierSize` 或 `magnifierBuilder`。`AndroidMenuStyle` 是核心 `PlatformMenuStyle` 的兼容别名。

系统分享、打开外部链接和 Android 文本处理只在本层发起；可用性取决于目标平台与宿主插件。

## 单独关闭放大镜和滚动条

给控件传参数即可，不必更换应用预设。例如，下面只关闭这份文档的放大镜和所在列表的滚动条：

```dart
import 'package:core_widgets/cores.dart' show DocsSelection, NoScrollbar;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:android_ui/android_ui.dart';

Widget reader(Widget child) => Scroll(
  scrollbar: const NoScrollbar(),
  children: [DocsSelection(showMagnifier: false, child: child)],
);
```

`AndroidScrollbar` 直接复用核心的 Android 滚动条，默认跟随明暗主题。

## 滚动条与下拉刷新

`AndroidComponents` 直接继承 `Components` 的[平台滚动条和刷新器](../core_widgets/lib/src/cores/scroll/README.md#平台预设)。列表有滚动范围时使用平台悬浮条，传入 `onRefresh` 即可启用下拉刷新。

```dart
Scroll(onRefresh: reload, children: rows)
```

Windows、macOS 和 Linux 悬停轨道显示滑块，悬停滑块时颜色加深。iOS 拖动时加宽滑块。Android 和 Fuchsia 使用窄边滚动条，Web 跟随浏览器对应的平台。停止滚动且鼠标离开后滑块会淡出。

交互按本次输入区分，不按平台区分。鼠标按下空白轨道立即定位，保持按下可继续拖动。手指或触控笔需要长按可见滑块，长按成功时触发一次系统默认反馈；短按不跳转。

单个列表可以独立定制，例如常驻显示，或用 `const NoScrollbar()` 关闭：

```dart
Scroll(
  scrollbar: const DesktopScrollbar(alwaysVisible: true),
  children: segments,
)
```

见[滚动条和下拉刷新共用同一列表的示例](../../example/lib/src/pages/refresh.dart)及[核心滚动条配置](../core_widgets/lib/src/cores/scroll/README.md#滚动条)。
