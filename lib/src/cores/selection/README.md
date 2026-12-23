# 文档选择与对象框选

应用只需导入 `package:base_ui/base_ui.dart`。文档和框选各有独立的根与控制器。输入框和编辑器通过 [ElEditableView](../editable/README.md) 使用共用交互。

## 文档选择、复制与监听

```dart
final controller = ElSelectionController();
ElDocsSelection(
  controller: controller,
  onSelectionChanged: (text) => print(text ?? '选区清空'),
  child: Column(children: [ElView(child: '第一段'), ElView(child: '第二段')]),
);
```

| API | 说明 |
| --- | --- |
| ElDocsSelection.enabled | 整个子树开关，默认 true |
| onSelectionChanged | 选中文本，null 表示清空 |
| controller.text / hasSelection | 当前文本与是否有选区；图片文本优先替代文本，再用源地址 |
| controller.selectAll / clear / copy | 全选当前作用域、清除、复制纯文本 |
| controller.addListener | 选区文本变化通知，解绑时移除 |

`ElView` 文本、`ElText`、图片和编辑器可参与文档选择。外部创建的控制器只能绑定一个根，视图释放时调用 `dispose()`。弹层中的内容可放置自己的 `ElDocsSelection`。

同一弹层里嵌套的 ElDocsSelection 并入最外层文档，选择统一由外层处理，拖选可以从内层拖出，也可以从外层拖入。内层仍处理快捷键：按下内层即由它持焦，Ctrl+A 只选中内层内容，Esc 和 Ctrl+C 作用于整个选区。内层 controller 只看自己的子树：`text` 是落在内层的部分，`selectAll` 只选内层，`clear` 清除整个选区。外层禁用、内层处在启用的选区岛里时，内层自成文档。

在应用根部的 `ElStyle.onSelection` 声明 `bgColor` 和 `color`，正文和编辑器逐项继承选区颜色。`platform_ui` 的桌面预设底色为 `#3367D1`，字色为白色。普通文档文本使用直角色带；编辑器的圆角由内核可覆写的 `selectionRadius` getter 控制，不属于样式声明。

文档选中的显式换行或段落边界与编辑器一样，在行末补一个当前字体空格宽的窄色块；空行同样可见。RTL 文本向左延伸，不铺满整行，也不改动文字布局或复制结果。

`ElTextResolver` 替换显示文本时，复制和高亮跟随译文。普通拖选参照浏览器对同一文本节点整串换字的处理：落在该节点内的端点分别移到偏移 0，其他端点不动。两端重合则高亮消失；跨段时，中间段的译文仍完整选中。全选命令作用于整个范围，译文变长也不会被旧长度截断。普通业务换字仍保留原选区偏移、按新长度裁剪。

只读的 `ElEditableView` 作为一个整体参与文档选择，拖选可以从源码跨到相邻正文，复制可包含已经滚出视口的行。页面拖过普通输入框或全选时，高亮并复制整个当前输入值。在输入框内起手可以选择和复制部分文字。鼠标按住拖出 Web 应用后，页面会继续滚动，松开即停止。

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
ElDocsSelection(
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
| `touchAutoScroll`、`mouseAutoScroll` | 纵向感应带为触摸 100、鼠标 20，横向均为 40。可用 `ElSelectionAutoScrollConfig` 自定义 |
| `verticalAutoScrollBeltExtent`、`horizontalAutoScrollBeltExtent` | 单独覆盖某一轴的感应距离，设为 0 时指针越界才起滚。编辑器纵向默认 0 |
| `clearOnTapOutside`、`clearOnEsc` | 默认允许点按外部或按 Esc 清空 |
| `showHandles`、`showToolbar`、`showMagnifier`、`contextMenuEnabled` | 允许相应反馈。Web 不挂载移动端浮层 |

嵌套文档由实际收录内容的外层根解释拖选。浮层读取起手位置所属根的 `ElComponents` 和显示开关。每轮按下时固定该次手势参数，过程中可切换外观。

## 独立使用反馈控件

从 `package:platform_ui/platform_ui.dart` 导入控件并在根部安装 `ElComponentProvider(components: const ElPlatformComponents(), child: app)`。三个控件都可脱离文档和编辑器使用。以下例子中的按钮只是普通命令。`sampleAt` 的偏移以镜框中心为原点。

```dart
final lens = GlobalKey<ElMagnifierState>();
final bar = GlobalKey<ElFloatingToolbarState>();
final grip = ElSelectionHandle(direction: .right, color: Color(0xff409eff));
final mirror = ElMagnifier(key: lens, focalPointOffset: Offset(0, 42));
final actions = ElFloatingToolbar(
  key: bar,
  items: [
    ElMenuItem(title: '上移', onPressed: () => lens.currentState?.sampleAt(Offset(0, -20))),
    ElMenuItem(title: '复位', onPressed: () => lens.currentState?.sampleAt(Offset.zero)),
  ],
);
```

父级可通过 `grip.visual.size` 和 `grip.visual.anchor` 对齐图形。Android 使用浅色或深色圆角面板，溢出项通过三点按钮展开。`showMore()`、`hideMore()` 操作这个菜单。iOS 使用 `showPage(index)` 翻页。桌面可横向滚动。

## 定制文档与编辑器的外观

```dart
class ReadingComponents extends ElPlatformComponents {
  @override
  get magnifierBuilder => null;

  @override
  Widget Function(BuildContext, List<ElMenuItem>, {required bool isAbove}) get floatingToolbarBuilder =>
      (context, items, {required isAbove}) => ElFloatingToolbar(items: items, isAbove: isAbove);
}

ElComponentProvider(
  components: ReadingComponents(),
  child: ElDocsSelection(child: page),
);
```

`handleBuilder` 可返回控件、尺寸和锚点，也可以针对一个方向返回 `null`。`magnifierBuilder` 声明镜框尺寸和按偏移采样的构建函数。`floatingToolbarBuilder` 和 `contextMenuContentBuilder` 接收普通 `ElMenuItem`。返回空槽位会停用相应反馈，保留高亮和复制能力。

按钮文案来自 `WidgetsLocalizations`。示例使用 SDK 的多语言代理。Android 的系统文字处理动作由宿主提供，应用图标是可选能力，参考 [示例接入](../../../../example/android/app/src/main/kotlin/com/example/example/MainActivity.kt)。

## 对象框选（实验）

```dart
final controller = ElBoxSelectionController();
ElView(
  style: ElStyle(width: 320, height: 240),
  child: ElBoxSelection(
    controller: controller,
    onSelectionChanged: (change) => print('选中 ${change.selectedCount} 项'),
    child: Wrap(children: [
      for (final id in ['a', 'b', 'c'])
        ElBoxSelectable(
          value: id,
          style: ElStyle(padding: EdgeInsets.all(12)),
          selectedStyle: ElStyle(bgColor: Color(0x553b82f6)),
          child: ElText(id),
        ),
    ]),
  ),
);
```

| API | 说明 |
| --- | --- |
| ElBoxSelectable.value | 同根内唯一稳定业务值；selectedStyle 叠加选中外观 |
| ElBoxSelection.enabled / dragThreshold / autoScroll / selectionColor | 开关、起拖距离、边缘自动滚动、选框颜色 |
| onSelectionChanged | 差集 added / removed 与 selectedCount，不复制完整集合 |
| controller.selectedValues / selectedCount / isSelected | 读取集合、数量和单项状态 |
| select / deselect / clear / selectAll | 操作稳定对象值；全选当前根已登记对象 |

对象框选仅用于桌面鼠标实验，尚不适用于生产环境；不提供文本复制或移动端句柄。完整行为约定保留在 [CONTRACT.md](CONTRACT.md)。
