# 文档选择与对象框选

应用只需导入 `package:base_ui/base_ui.dart`。文档和框选各有独立的根与控制器。输入框和编辑器通过 [Editable](../editable/README.md) 使用共用交互。

## 文档选择、复制与监听

```dart
final controller = SelectionController();
DocsSelection(
  controller: controller,
  onSelectionChanged: (text) => print(text ?? '选区清空'),
  child: Column(children: [Div(child: '第一段'), Div(child: '第二段')]),
);
```

| API | 说明 |
| --- | --- |
| DocsSelection.enabled | 整个子树开关，默认 true |
| onSelectionChanged | 选中文本，null 表示清空 |
| controller.text / hasSelection | 当前文本与是否有选区；图片文本优先替代文本，再用源地址 |
| controller.selectAll / clear / copy | 全选当前作用域、清除、复制纯文本 |
| controller.addListener | 选区文本变化通知，解绑时移除 |

`Div` 文本、`Text`、图片和编辑器可参与文档选择。外部创建的控制器只能绑定一个根，视图释放时调用 `dispose()`。弹层中的内容可放置自己的 `DocsSelection`。

同一弹层里嵌套的 DocsSelection 并入最外层文档，选择统一由外层处理，拖选可以从内层拖出，也可以从外层拖入。内层仍处理快捷键：按下内层即由它持焦，Ctrl+A 只选中内层内容，Esc 和 Ctrl+C 作用于整个选区。内层 controller 只看自己的子树：`text` 是落在内层的部分，`selectAll` 只选内层，`clear` 清除整个选区。外层禁用、内层处在启用的选区岛里时，内层自成文档。

在 `Components.style` 或 `ComponentProvider.style` 中通过 `onSelection` 声明选区的 `bgColor` 和 `color`，正文和编辑器从祖先 `Div` 逐项继承，局部可只改其中一项。未配置时使用半透明蓝底，保留原文字颜色。普通文档文本使用直角色带；编辑器的圆角由内核可覆写的 `selectionRadius` getter 控制，不属于样式声明。

文档选中的显式换行或段落边界与编辑器一样，在行末补一个当前字体空格宽的窄色块；空行同样可见。RTL 文本向左延伸，不铺满整行，也不改动文字布局或复制结果。

`TextResolver` 替换显示文本时，复制和高亮跟随译文。普通拖选参照浏览器对同一文本节点整串换字的处理：落在该节点内的端点分别移到偏移 0，其他端点不动。两端重合则高亮消失；跨段时，中间段的译文仍完整选中。全选命令作用于整个范围，译文变长也不会被旧长度截断。普通业务换字仍保留原选区偏移、按新长度裁剪。

只读的 `Editable` 作为一个整体参与文档选择，拖选可以从源码跨到相邻正文，复制可包含已经滚出视口的行。页面拖过普通输入框或全选时，高亮并复制整个当前输入值。在输入框内起手可以选择和复制部分文字。鼠标按住拖出 Web 应用后，页面会继续滚动，松开即停止。

桌面单击正文可作为下一次 Shift 点击的起点。双击后拖动按词扩选，三击后拖动按段扩选。按住鼠标从滚动区拖出再返回时，原来的字符、词或段继续作为起点，边缘滚动沿按下时的视口及其祖先进行。

选区手势显式忽略双击判定延迟：单击确认时立即定位光标或清空选区，双击和三击继续正常识别，不受全局 `ignoreDoubleTapDelay` 默认值影响。

文档中的鼠标拖选、触摸长按拖选和句柄拖动进入行间、段间或正文上下方空白时，纵向沿用活动端所在行带，横向仍按指针位置持续更新范围与高亮；进入另一行带后切换所属行。在空白中松开保留最后更新的范围。编辑器与输入框的鼠标拖选遵循同一规则；进入能够继续滚动的边缘感应带或正文实际滚动后，仍按视口边缘投影并扩展范围。

移动端触摸仅通过长按选中内容，双击和三击不选词或选段。输入框和编辑器遵循同一规则，连续点击仍按普通点击定位光标。

鼠标按下后，如果尚未开始拖动而滚动已使原坐标命中另一字符，本次移动只更新折叠位置。拖选成立后使用滚轮，则继续从原位置伸缩选区。

### 虚拟条目

使用 El 的构建式或回收式 sliver 时，选区随条目移动。拖选经过的条目离屏后仍参与复制，重新出现时恢复高亮。Ctrl+A 和控制器的 `selectAll()` 先选当前视口内的条目。此后每次滚动，新进入视口的条目继续加入当前选区。复制保持文档顺序，缓存区的预建条目在可见后才纳入全选。

已回收的选中条目通过快照复制，不为离屏快照保留解析器订阅。更换或关闭解析器后，这些快照中的译文先恢复原文；条目重新挂载时再使用当前显示文本，按上述规则校准端点。

## 配置交互

文档根直接接收手势参数。长按可以选词或选段，触摸与鼠标可以使用不同的滚动曲线。

```dart
DocsSelection(
  longPressSelection: .paragraph,
  verticalAutoScrollBeltExtent: 35,
  horizontalAutoScrollBeltExtent: 50,
  showMagnifier: false,
  child: page,
);
```

| 参数 | 默认行为 |
| --- | --- |
| `dragThreshold`、`longPressDelay` | 鼠标移动 4 个逻辑像素后起拖。iOS 长按 500 ms，其他平台 400 ms |
| `longPressSelection`、`longPressAutoScrollThreshold` | 按词选择。文档长按后移动 100 个逻辑像素才启用边缘滚动 |
| `touchAutoScroll`、`mouseAutoScroll` | 纵向感应带为触摸 100、鼠标 20，横向均为 40。可用 `SelectionAutoScrollConfig` 自定义 |
| `verticalAutoScrollBeltExtent`、`horizontalAutoScrollBeltExtent` | 单独覆盖某一轴的感应距离，设为 0 时指针越界才起滚。编辑器纵向默认 0 |
| `clearOnTapOutside`、`clearOnEsc` | 默认允许点按外部或按 Esc 清空 |
| `showHandles`、`showToolbar`、`showMagnifier`、`contextMenuEnabled` | 允许相应反馈。Web 不挂载移动端浮层 |

嵌套文档由实际收录内容的外层根解释拖选。浮层读取起手位置所属根的 `Components` 和显示开关。每轮按下时固定该次手势参数，过程中可切换外观。

## 独立使用反馈控件

从 `package:base_ui/base_ui.dart` 导入控件。句柄、工具条和放大镜都可以独立使用。

移动端直接使用 `const SelectionHandle()` 即可显示居中句柄。文档和编辑器按文字方向自动选择左右句柄，Android 和 Fuchsia 使用水滴，iOS 使用圆点和竖杆。桌面端默认不显示，独立使用时可以显式指定样式：

```dart
const SelectionHandle(direction: .left, style: SelectionHandleStyle.android());
const SelectionHandle(direction: .right, style: SelectionHandleStyle.ios(), stemLength: 24);
```

独立句柄只绘制图形。选区负责拖动和至少 44 × 44 的触摸热区。单个文档用 `showHandles: false` 关闭句柄，编辑器用 `enabledSelectionHandles: false`。

独立的 `Magnifier`、文档拖选和编辑器拖选共用 `Components.magnifierStyle`。iOS 默认使用蓝色描边镜框，Android 和 Fuchsia 使用胶囊形镜框，桌面端默认不显示。单个文档可用 `showMagnifier: false` 关闭，编辑器用 `enabledMagnifier: false`。

独立使用时可以用 `style` 指定 `const MagnifierStyle.android()` 或 `const MagnifierStyle.ios()`，不受平台预设限制。下面的按钮控制放大镜，`sampleAt` 的偏移以镜框中心为原点。

```dart
final lens = GlobalKey<MagnifierState>();
final mirror = Magnifier(key: lens, style: const MagnifierStyle.android(), focalPointOffset: Offset(0, 42));
final actions = FloatingToolbar(
  items: [
    MenuItem(title: '上移', onPressed: () => lens.currentState?.sampleAt(Offset(0, -20))),
    MenuItem(title: '复位', onPressed: () => lens.currentState?.sampleAt(Offset.zero)),
  ],
);
```

工具条自动把放不下的操作收入三点菜单。面板的展开和收起由工具条自己管理，不需要传入 Key。

## 定制文档与编辑器的选区浮层

文档和编辑器只提供剪切、复制、粘贴、全选等菜单项，右键菜单与应用其他位置一样使用 `ContextMenu`。覆写 `Components.menuStyleBuilder` 可统一菜单外观，覆写 `contextMenuTransitionBuilder` 可统一弹出动画。菜单项的 `Shortcut` 同时提供提示和按键匹配，不需要另外注册。

单个文档用 `contextMenuEnabled: false` 关闭右键菜单，编辑器用 `enabledContextMenu: false`。移动端的选区工具条独立通过 `floatingToolbarBuilder` 定制。

`isAbove` 描述工具条**已经位于**选区的哪一侧，不能用它移动工具条。复用默认工具条时直接返回 `FloatingToolbar(items: items, isAbove: isAbove)`。自己实现更多菜单时，`true` 优先向上展开，`false` 优先向下展开，空间不足再换方向，尽量不遮住选区。

例如，下面用深色横向滚动条替换三点菜单。它没有二级面板，因此不需要根据 `isAbove` 调整方向。已有组件预设时，把 getter 加到现有预设中即可。

```dart
import 'package:base_ui/base_ui.dart';
import 'package:base_ui/base_widgets.dart' show Button;

class ReadingComponents extends Components {
  const ReadingComponents();

  @override
  FloatingToolbarBuilder get floatingToolbarBuilder =>
      (context, items, {required isAbove}) => Div(
        style: const Style(bgColor: Color(0xff242424), userSelect: .none),
        child: Scroll.single(
          primary: false,
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in items)
                if (!item.isDivider) _action(item),
            ],
          ),
        ),
      );

  Widget _action(MenuItem item) {
    final run = item.disabled ? null : item.onPressed;
    return Button(
      disabled: run == null,
      onTap: run == null ? null : (_) => run(),
      style: Style(
        padding: const EdgeInsets.all(12),
        color: const Color(0xffffffff),
        opacity: run == null ? .4 : 1,
      ),
      child: Text('${item.title}'),
    );
  }
}

Widget readingPage(Widget page) => ComponentProvider(
  components: const ReadingComponents(),
  child: DocsSelection(child: page),
);
```

`items` 已按展示顺序提供本地化标题和命令。使用 `item.onPressed` 执行操作，不要根据标题判断是复制还是粘贴。即使有回调，也要遵守 `item.disabled`。

在组件预设中覆写 `SelectionHandleStyle get selectionHandleStyle => const ReadingHandles();` 即可自定义句柄。`anchor` 是句柄中与文本端点底部重合的位置，`stemLength` 是当前行高。下面只显示选区两端的方形句柄，不显示光标句柄：

```dart
class ReadingHandles extends SelectionHandleStyle {
  const ReadingHandles();

  @override
  SelectionHandleSpec? build(
    BuildContext context, {
    required SelectionHandleDirection direction,
    required Color color,
    required double stemLength,
  }) {
    if (direction == .center) return null;
    return (
      size: const Size.square(16),
      anchor: direction == .left ? const Offset(16, 0) : Offset.zero,
      child: Div(style: Style(bgColor: color)),
    );
  }
}
```

将 `selectionHandleStyle` 或 `magnifierStyle` 覆写为 `null` 可停用相应反馈，保留高亮和复制能力。

自定义镜框时继承 `MagnifierStyle`，并在组件预设中覆写 `MagnifierStyle get magnifierStyle => const ReadingLens();`。选区先用 `size` 计算位置和遮挡，再把相对采样点和动画透明度交给 `build`。不需要自行插入浮层或跟踪手指。

```dart
class ReadingLens extends MagnifierStyle {
  const ReadingLens();

  @override
  Size get size => const Size(112, 52);

  @override
  Widget build(BuildContext context, {required Offset focalPointOffset, required double opacity}) {
    return RawMagnifier(
      size: size,
      focalPointOffset: focalPointOffset,
      magnificationScale: 1.5,
      decoration: MagnifierDecoration(opacity: opacity, shape: const StadiumBorder()),
    );
  }
}
```

按钮文案来自 `WidgetsLocalizations`。示例使用 SDK 的多语言代理。Android 的系统文字处理动作由宿主提供，应用图标是可选能力，参考 [示例接入](../../../../example/android/app/src/main/kotlin/com/example/example/MainActivity.kt)。

## 对象框选（实验）

```dart
final controller = BoxSelectionController();
Div(
  style: Style(width: 320, height: 240),
  child: BoxSelection(
    controller: controller,
    onSelectionChanged: (change) => print('选中 ${change.selectedCount} 项'),
    child: Wrap(children: [
      for (final id in ['a', 'b', 'c'])
        BoxSelectable(
          value: id,
          style: Style(padding: EdgeInsets.all(12)),
          selectedStyle: Style(bgColor: Color(0x553b82f6)),
          child: Text(id),
        ),
    ]),
  ),
);
```

| API | 说明 |
| --- | --- |
| BoxSelectable.value | 同根内唯一稳定业务值；selectedStyle 叠加选中外观 |
| BoxSelection.enabled / dragThreshold / autoScroll / selectionColor | 开关、起拖距离、边缘自动滚动、选框颜色 |
| onSelectionChanged | 差集 added / removed 与 selectedCount，不复制完整集合 |
| controller.selectedValues / selectedCount / isSelected | 读取集合、数量和单项状态 |
| select / deselect / clear / selectAll | 操作稳定对象值；全选当前根已登记对象 |

对象框选仅用于桌面鼠标实验，尚不适用于生产环境；不提供文本复制或移动端句柄。完整行为约定保留在 [CONTRACT.md](CONTRACT.md)。
