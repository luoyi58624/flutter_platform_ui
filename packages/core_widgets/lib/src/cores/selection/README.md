# 文档选择与对象框选

从 `package:core_widgets/cores.dart` 导入选区组件和控制器。文档和框选各有独立的根与控制器。输入框和编辑器通过 [Editable](../editable/README.md) 使用共用交互。

## 文档选择、复制与监听

如果同一文件还需要 Flutter 的 Material 组件，用 `import 'package:flutter/material.dart' hide SelectionArea;` 避免同名冲突。

```dart
final controller = SelectionController();
SelectionArea(
  controller: controller,
  onSelectionChanged: (text) => print(text ?? '选区清空'),
  child: Column(children: [Div(child: '第一段'), Div(child: '第二段')]),
);
```

| API | 说明 |
| --- | --- |
| SelectionArea.enabled | 整个子树开关，默认 true |
| onSelectionChanged | 选中文本，null 表示清空 |
| controller.text / hasSelection | 当前文本与是否有选区；图片文本优先替代文本，再用源地址 |
| controller.selectAll / clear / copy | 全选当前作用域、清除、复制纯文本 |
| controller.addListener | 选区文本变化通知，解绑时移除 |

`Div` 文本、`Text`、图片和编辑器可参与文档选择。外部创建的控制器只能绑定一个根，视图释放时调用 `dispose()`。弹层中的内容可放置自己的 `SelectionArea`。

同一弹层里嵌套的 SelectionArea 并入最外层文档，选择统一由外层处理，拖选可以从内层拖出，也可以从外层拖入。内层仍处理快捷键：按下内层即由它持焦，Ctrl+A 只选中内层内容，Esc 和 Ctrl+C 作用于整个选区。内层 controller 只看自己的子树：`text` 是落在内层的部分，`selectAll` 只选内层，`clear` 清除整个选区。外层禁用、内层处在启用的选区岛里时，内层自成文档。

在祖先 `Div.style` 或 `App.style` 中通过 `onSelection` 声明选区的 `bgColor` 和 `color`，正文和编辑器从祖先 `Div` 逐项继承，局部可只改其中一项。未配置时使用半透明蓝底，保留原文字颜色。普通文档文本使用直角色带；编辑器的圆角由内核可覆写的 `selectionRadius` getter 控制，不属于样式声明。

混排的标题、高亮、上下标和按键文字共享所在行的选区高度。上下标只移动字形，按键的水平内边距和边框不属于文字。拖选可以停在 `WidgetSpan` 子文字内部；跨段时不切换绘制方式，复制按占位所在位置拼接，不额外插入换行。

显式换行和段落边界可以单独选中，在行末补一个空格宽的色块；RTL 向左延伸。复制普通块间的边界得到一个换行，段落 P 后得到两个，自动折行不插入换行。禁选的行内占位不着色；userSelect 为 all 时点击、拖入或长按选择整个作用域。

`TextResolver` 替换显示文本时，复制和高亮跟随译文。普通拖选参照浏览器对同一文本节点整串换字的处理：落在该节点内的端点分别移到偏移 0，其他端点不动。两端重合则高亮消失；跨段时，中间段的译文仍完整选中。全选命令作用于整个范围，译文变长也不会被旧长度截断。普通业务换字仍保留原选区偏移、按新长度裁剪。

只读的 `Editable` 作为一个整体参与文档选择，拖选可以从源码跨到相邻正文，复制可包含已经滚出视口的行。页面拖过普通输入框或全选时，高亮并复制整个当前输入值。在输入框内起手可以选择和复制部分文字。鼠标按住拖出 Web 应用后，页面会继续滚动，松开即停止。

鼠标单击正文可作为 Shift 点击的起点。文档根持焦时 Shift 配合左右键、Home、End 移动活动端。双击选词、三击选段及后续拖动按整段文字计算，行内样式不切断单词。Windows 鼠标双击会选中词尾空格，按词拖动不包含末尾空格。中日韩文字在 Windows 和 Web 优先查询系统或浏览器词典，不可用时沿用 Flutter 的词边界。

选区手势显式忽略双击判定延迟：单击确认时立即定位光标或清空选区，双击和三击继续正常识别，不受全局 `ignoreDoubleTapDelay` 默认值影响。

文档鼠标拖选进入块的下外边距时投影到下一段；进入 Flex 间距时取较近的一段，中点归下一段，不依赖经过的路径。触摸长按、句柄拖动以及编辑器和输入框继续沿用活动行。横坐标随指针更新，进入可滚动的边缘感应带或实际滚动后按视口边缘扩展。

触摸通过长按选词或选段，双击和三击不创建选区。输入框和编辑器连续点击仍按普通点击定位光标。桌面触屏也能长按选词，换用鼠标在正文拖选时会收起触摸浮层。

每次按下时确定选择方式。文档在滚动区域内会参考该区域允许拖动内容的设备：例如把鼠标加入 `dragDevices` 后，鼠标拖动用于滚动，长按才选词。可编辑正文把鼠标、手写笔和倒置手写笔视为精确指针，可直接拖选。

鼠标按下后，如果尚未开始拖动而滚动已使原坐标命中另一字符，本次移动只更新折叠位置。拖选成立后使用滚轮，则继续从原位置伸缩选区。

### 虚拟条目

使用 El 的构建式或回收式 sliver 时，选区随条目移动。拖选经过的条目离屏后仍参与复制，重新出现时恢复高亮。Ctrl+A 和控制器的 `selectAll()` 先选当前视口内的条目。此后每次滚动，新进入视口的条目继续加入当前选区。复制保持文档顺序，缓存区的预建条目在可见后才纳入全选。

已回收的选中条目通过快照复制，不为离屏快照保留解析器订阅。更换或关闭解析器后，这些快照中的译文先恢复原文；条目重新挂载时再使用当前显示文本，按上述规则校准端点。

## 配置交互

文档根直接接收手势参数。编辑器与文档选区共用鼠标起拖距离和滚动曲线。编辑器的边缘感应带和长按后激活滚动的位移按平台区分：桌面端均为 0（越界才滚动），移动端单行输入框均为 20 个逻辑像素，多行沿用下表的文档默认值。

```dart
SelectionArea(
  longPressSelection: .paragraph,
  verticalAutoScrollBeltExtent: 35,
  horizontalAutoScrollBeltExtent: 50,
  showMagnifier: false,
  child: page,
);
```

| 参数 | 默认行为 |
| --- | --- |
| `dragThreshold`、`longPressDelay` | 鼠标移动超过 4 个逻辑像素后起拖。iOS 长按 500 ms，其他平台 400 ms |
| `longPressSelection`、`longPressAutoScrollThreshold` | 按词选择。长按后从按下点移动满 100 个逻辑像素才启用边缘滚动 |
| `touchAutoScroll`、`mouseAutoScroll` | 纵向感应带为触摸 100、鼠标 20，横向均为 40。可用 `SelectionAutoScrollConfig` 自定义 |
| `verticalAutoScrollBeltExtent`、`horizontalAutoScrollBeltExtent` | 单独覆盖某一轴的感应距离，设为 0 时指针越界才起滚 |
| `clearOnTapOutside`、`clearOnEsc` | 默认允许点按外部或按 Esc 清空 |
| `showHandles`、`showToolbar`、`showMagnifier`、`contextMenuEnabled` | 允许相应反馈。Web 不挂载触摸浮层 |

嵌套文档由实际收录内容的外层根解释拖选。浮层读取起手位置所属根的样式环境和显示开关。每轮按下时固定该次手势参数，过程中可切换外观。

## 独立使用反馈控件

句柄、放大镜的构建函数和 `SelectionStyle` 从 `package:core_widgets/style.dart` 导入，`Menu` 和 `FloatingToolbar` 从 `package:core_widgets/cores.dart` 导入。

文档和编辑器按文字方向选择左右句柄。iOS 默认用 `buildIosHandle` 绘制圆点和竖杆，其他平台用 `buildAndroidHandle` 绘制水滴，折叠光标统一使用居中水滴。独立展示时直接取返回值的 `child`：

```dart
final handle = buildIosHandle(
  context,
  direction: .right,
  color: const Color(0xff409eff),
  stemLength: 24,
);
final visual = handle.child;
```

构建函数返回图形、尺寸和锚点，选区宿主负责拖动和至少 44 × 44 的触摸热区。单个文档用 `showHandles: false` 关闭句柄，编辑器用 `enabledSelectionHandles: false`。

选区的放大镜使用 Flutter 的 `RawMagnifier`。iOS 默认用 `buildIosMagnifier` 绘制蓝色描边镜框，其他平台用 `buildAndroidMagnifier` 绘制胶囊形镜框。单个文档可用 `showMagnifier: false` 关闭，编辑器用 `enabledMagnifier: false`。

独立使用时可直接调用平台函数。采样点以镜框中心为原点，移动时更新 `focalPointOffset` 即可。

```dart
final mirror = buildAndroidMagnifier(
  context,
  size: const Size(100, 48),
  focalPointOffset: const Offset(0, 42),
  opacity: 1,
);
```

工具条自动把放不下的操作收入三点菜单。面板的展开和收起由工具条自己管理，不需要传入 Key。

## 定制文档与编辑器的选区浮层

文档和编辑器通过 `Components.instance.selectionStyle` 读取[选区样式](../../styles/selection/index.dart)。跨文档选区使用起手位置的整份样式。两个菜单回调的签名都是 `Widget Function(BuildContext context, SelectionMenuState state)`，不需要自己创建第二个 Overlay。

没有 Provider 时，`const Components()` 默认提供右键菜单、浮动工具栏、句柄和放大镜。`SelectionMenus.items(context, state)` 按宿主能力提供剪切、复制、粘贴和全选。右键菜单保留快捷键和禁用项，触屏工具栏只显示可执行的操作。

只改一份文档时，直接用 `SelectionArea(showHandles: false, showMagnifier: false, child: document)`。如果整个阅读应用只需要标准菜单和工具栏，可以在入口预设中覆写 `selectionStyle`：

```dart
class ReadingStyle extends SelectionStyle {
  const ReadingStyle();

  @override
  SelectionHandleBuilder? get handleBuilder => null;

  @override
  SelectionMagnifierBuilder? get magnifierBuilder => null;
}

class ReadingComponents extends Components {
  const ReadingComponents();

  @override
  SelectionStyle get selectionStyle => const ReadingStyle();
}
```

在 `main()` 中设置 `Components.instance = const ReadingComponents();`。用品牌库时继承该品牌的预设，不要另外安装基础预设。

例如，使用 Material 2 的分享、打开链接和系统文本处理时，继承 `AndroidComponents` 和 `AndroidSelectionStyle`，在应用入口安装 `const AppComponents()`：

```dart
class AppComponents extends AndroidComponents {
  const AppComponents();

  @override
  SelectionStyle get selectionStyle => const AppSelectionStyle();
}

class AppSelectionStyle extends AndroidSelectionStyle {
  const AppSelectionStyle();

  @override
  SelectionMenuBuilder? get contextMenuBuilder => (context, state) => SelectionMenuPositioned(
    state: state,
    builder: (context, placement) => Button(
      disabled: !state.canCopy,
      onTap: (_) {
        state.copy();
        state.close();
      },
      child: '复制',
    ),
  );

  @override
  SelectionMenuBuilder? get floatingToolbarBuilder => (context, state) =>
      AndroidSelectionMenus.toolbarWith(
        state,
        builder: (_, items, {required isAbove}) =>
            FloatingToolbar(items: items, isAbove: isAbove),
      );
}
```

直接返回 `Center`、`Stack` 等 Widget 可以完全自定义布局。`state.geometry` 提供锚点、视口和句柄避让量。`close()` 只关闭本轮菜单，`clearSelection()` 才清空选区。等待异步操作后先检查 `state.isActive`，不要跨选区缓存命令。`canPaste` 仅表示允许尝试粘贴。

关闭右键菜单可以设置单个文档的 `contextMenuEnabled: false` 或编辑器的 `enabledContextMenu: false`。两个回调可以独立置空，不影响普通 `ContextMenu`。`isAbove` 表示已计算出的工具条方向，不是定位输入。

覆写 `handleBuilder` 即可自定义句柄。`anchor` 是句柄中与文本端点底部重合的位置，`stemLength` 是当前行高。构建函数返回 `null` 只隐藏当前方向。下面只显示选区两端的方形句柄，不显示光标句柄：

```dart
class SquareHandleStyle extends SelectionStyle {
  const SquareHandleStyle();

  @override
  SelectionHandleBuilder get handleBuilder =>
      (context, {required direction, required color, required stemLength}) {
        if (direction == .center) return null;
        return (
          size: const Size.square(16),
          anchor: direction == .left ? const Offset(16, 0) : Offset.zero,
          child: Div(style: Style(bgColor: color)),
        );
      };
}
```

让 `handleBuilder` 或 `magnifierBuilder` 这个 getter 返回 `null` 可停用整个控件，保留高亮和复制能力。

只改变尺寸时覆写 `magnifierSize` 即可。选区先用这个尺寸计算边界和句柄遮挡，再把相同尺寸、相对最终中心的采样偏移和动画透明度交给 `magnifierBuilder`：

```dart
class LensStyle extends SelectionStyle {
  const LensStyle();

  @override
  Size get magnifierSize => const Size(112, 52);

  @override
  SelectionMagnifierBuilder get magnifierBuilder =>
      (context, {required size, required focalPointOffset, required opacity}) => RawMagnifier(
        size: size,
        focalPointOffset: focalPointOffset,
        magnificationScale: 1.5,
        decoration: MagnifierDecoration(opacity: opacity, shape: const StadiumBorder()),
      );
}
```

按钮文案来自 `WidgetsLocalizations`。示例使用 SDK 的多语言代理。Android 的系统文字处理动作由宿主提供，应用图标是可选能力，参考 [示例接入](../../../../../../example/android/app/src/main/kotlin/com/example/example/MainActivity.kt)。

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
