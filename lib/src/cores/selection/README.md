# Selection

导入 `package:flutter/widgets.dart`、`package:el_flutter/components.dart`、`package:el_flutter/views.dart` 和 `package:el_ui/widgets.dart`。文本和图片的文档选区与对象框选各用独立根和控制器。

## 文档选择、复制与监听

```dart
final controller = ElSelectionController();
ElDocsSelection(
  controller: controller,
  onSelectionChanged: (text) => debugPrint(text ?? '选区清空'),
  child: Column(children: [ElView(child: '第一段'), ElView(child: '第二段')]),
);
ElButton(onPressed: controller.selectAll, child: '全选');
ElButton(onPressed: () => controller.copy(), child: '复制');
ElButton(onPressed: controller.clear, child: '清除');
```

| API | 说明 |
| --- | --- |
| ElDocsSelection.enabled | 整个子树开关，默认 true |
| onSelectionChanged | 选中文本，null 表示清空 |
| controller.text / hasSelection | 当前文本与是否有选区；图片文本优先替代文本，再用源地址 |
| controller.selectAll / clear / copy | 全选当前作用域、清除、复制纯文本 |
| controller.addListener | 选区文本变化通知，解绑时移除 |

ElView 文本、支持的图片和编辑器参与文档选择。Flutter 原生 `Text` 和 `RichText` 不参与 El 文档选区。外部创建的 controller 只能绑定一个根，在视图生命周期内持有并 dispose。弹层内的选择由该弹层自己的 ElDocsSelection 提供。

文档、只读编辑器和测试统一使用 `ElDocsSelection`，构造器只接收 child、enabled、controller、onSelectionChanged 和 key。交互策略与外观统一通过 `ElSelectionConfiguration` 注入 `ElSelectionBehavior`。

同一弹层里嵌套的 ElDocsSelection 并入最外层文档，选择统一由外层处理，拖选可以从内层拖出，也可以从外层拖入。内层仍处理快捷键：按下内层即由它持焦，Ctrl+A 只选中内层内容，Esc 和 Ctrl+C 作用于整个选区。内层 controller 只看自己的子树：`text` 是落在内层的部分，`selectAll` 只选内层，`clear` 清除整个选区。外层禁用、内层处在启用的选区岛里时，内层自成文档。

在应用根部的 `ElView.style.selection` 声明 `bgColor` 和 `color`，正文和编辑器逐项继承选区颜色。桌面默认底色为 `#3367D1`，字色为白色。普通文档文本使用直角色带；编辑器的圆角由内核可覆写的 `selectionRadius` getter 控制，不属于样式声明。

文档选中的显式换行或段落边界与编辑器一样，在行末补一个当前字体空格宽的窄色块；空行同样可见。RTL 文本向左延伸，不铺满整行，也不改动文字布局或复制结果。

`ElTextResolver` 替换显示文本时，复制和高亮跟随译文。普通拖选参照浏览器对同一文本节点整串换字的处理：落在该节点内的端点分别移到偏移 0，其他端点不动。两端重合则高亮消失；跨段时，中间段的译文仍完整选中。全选命令作用于整个范围，译文变长也不会被旧长度截断。普通业务换字仍保留原选区偏移、按新长度裁剪。

拖选使用实际滚动视口内侧的感应带；两轴可通过 `ElSelectionBehavior.verticalAutoScrollBeltExtent` 和 `horizontalAutoScrollBeltExtent` 独立设置，设为 `0` 时越出对应边缘才起滚。嵌套文档由所属的外层文档根配置。

只读编辑器（包括 `ElEditor` 的只读模式和 `ElCodeView` 预览）作为一个整体参与文档选择，拖选可以从源码跨到相邻正文，复制可包含已经滚出视口的行。页面拖过普通输入框或全选时，高亮并复制整个当前输入值。在输入框内起手可以选择和复制部分文字。鼠标按住拖出 Web 应用后，页面会继续滚动，松开即停止。

桌面单击正文可作为下一次 Shift 点击的起点。双击后拖动按词扩选，三击后拖动按段扩选。按住鼠标从滚动区拖出再返回时，原来的字符、词或段继续作为起点，边缘滚动沿按下时的视口及其祖先进行。

选区手势显式忽略双击判定延迟：单击确认时立即定位光标或清空选区，双击和三击继续正常识别，不受全局 `ignoreDoubleTapDelay` 默认值影响。

文档中的鼠标拖选、触摸长按拖选和句柄拖动进入行间、段间或正文上下方空白时，纵向沿用活动端所在行带，横向仍按指针位置持续更新范围与高亮；进入另一行带后切换所属行。在空白中松开保留最后更新的范围。编辑器与输入框的鼠标拖选遵循同一规则；进入能够继续滚动的边缘感应带或正文实际滚动后，仍按视口边缘投影并扩展范围。

移动端触摸仅通过长按选中内容，双击和三击不选词或选段。输入框和编辑器遵循同一规则，连续点击仍按普通点击定位光标。

鼠标按下后，如果尚未开始拖动而滚动已使原坐标命中另一字符，本次移动只更新折叠位置。拖选成立后使用滚轮，则继续从原位置伸缩选区。

### 虚拟条目

使用 El 的构建式或回收式 sliver 时，选区随条目移动。拖选经过的条目离屏后仍参与复制，重新出现时恢复高亮。Ctrl+A 和控制器的 `selectAll()` 先选当前视口内的条目。此后每次滚动，新进入视口的条目继续加入当前选区。复制保持文档顺序，缓存区的预建条目在可见后才纳入全选。

已回收的选中条目通过快照复制，不为离屏快照保留解析器订阅。更换或关闭解析器后，这些快照中的译文先恢复原文；条目重新挂载时再使用当前显示文本，按上述规则校准端点。

## 自动滚动阈值

配置定义在 `configuration/index.dart`，通过行为注入，不在 ElDocsSelection 构造器上重复配置：

```dart
ElSelectionConfiguration(
  behavior: ElSelectionConfiguration.of(context).copyWith(
    verticalAutoScrollBeltExtent: 35,
    horizontalAutoScrollBeltExtent: 50,
  ),
  child: ElDocsSelection(child: page),
);
```

文档纵向默认触摸 100、鼠标 20，横向默认 40；编辑器纵向默认 0。配置为 0 时越出该轴视口才开始滚动。修改感应距离保留原有速度曲线，copyWith 关闭控件也会保留原交互与滚动配置。

## 交互策略与控件外观

| 实现 | 职责 |
| --- | --- |
| `SelectionSessionPolicy` | 文档或编辑器解析后的会话配置，供 `SelectionSession` 执行交互 |
| `ElSelectionBehavior` | 唯一行为入口：平台交互默认值、长按、拖选、触觉反馈、边缘滚动、控件显隐、外观与动画 |
| `SelectionHost` | 结合会话状态、交互策略和宿主显隐开关，管理控件的挂载、动作与生命周期 |

文档和编辑器都读取最近的 `ElSelectionConfiguration`。`ElSelectionBehavior` 解析平台默认值与文档／编辑宿主的必要差异，再交给内部 SelectionSessionPolicy 执行；不再存在平行的 Controls 类型、平台子类或配置作用域。

句柄、放大镜和工具条须同时满足会话状态、`ElSelectionBehavior` 的显示策略与宿主显隐状态，且 `ElSelectionBehavior` 提供非空外观。显示开关为 true 仅表示允许显示，不会补出外观；右键菜单由会话请求、菜单开关及对应构建函数共同控制。Web 不创建移动端句柄、放大镜和工具条。

## 句柄、放大镜与工具条

`package:el_flutter/views.dart` 导出 `ElSelectionBehavior` 和 `ElSelectionConfiguration`，默认行为提供平台句柄、放大镜、移动工具条与桌面菜单。与 ScrollBehavior / ScrollConfiguration 一样，配置传递行为对象，宿主按需调用构建函数。文档和编辑器自动读取最近的配置：

```dart
ElSelectionConfiguration(
  behavior: const MySelectionBehavior(),
  child: page,
);

class MySelectionBehavior extends ElSelectionBehavior {
  const MySelectionBehavior();

  @override
  Widget? buildToolbar(BuildContext context, List<ContextMenuButtonItem> items, {required bool isAbove}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final item in items)
        ElButton(onPressed: item.onPressed, child: item.label),
    ],
  );
}
```

四个构建入口均提供默认实现。上例定制浮动工具条，未覆写的入口沿用默认行为。没有 Configuration 时使用 `ElSelectionBehavior` 的默认实现；注入自定义行为后使用最近的行为对象，构建函数返回 `null` 即关闭对应控件。构建函数使用实际调用位置的上下文；行为类型变化时通知宿主，同类型实例通过 `shouldNotify` 判断。

局部只关闭某个控件时，从祖先行为派生，保留其它实现与动画：

```dart
ElSelectionConfiguration(
  behavior: ElSelectionConfiguration.of(context).copyWith(toolbar: false),
  child: page,
);
```

`copyWith` 支持 handles、magnifier、toolbar、contextMenu，true 恢复原行为的构建函数，不能开启原行为未实现的控件。

- `buildHandle(context, type, lineHeight, color)` 返回 `ElSelectionHandle`，包含外观、尺寸、锚点与热区。
- `buildMagnifier(context, info, animationValue: ...)` 返回 `ElSelectionMagnifier`，包含外观与全局定位矩形。采样偏移相对于放大镜中心。
- `buildToolbar(context, items, {isAbove})` 构建工具条本体，`ContextMenuButtonItem` 的动作已绑定当前选区；返回 `null` 隐藏工具条。
- `buildContextMenu(context, items, {isAbove})` 独立构建右键菜单，返回 `null` 时不创建 Overlay、键盘监听或菜单打开状态。

控件实现不负责插入 Overlay、修改选区或接管手势。`ElSelectionBehavior.createHandle` 可统一扩展最小热区；`createMagnifier` 可统一处理安全区、键盘避让和采样坐标。跟随动画、端点换边与滚动同步由底层完成。返回 `null` 同时移除对应热区、遮挡或后台动作准备，详见 [附属层机制](configuration/binding/README.md)。

句柄与放大镜的默认绘制位于 `configuration/default/`。桌面选区使用 [ElContextMenu](../context_menu/index.dart) 定位，由 [ElMenu](../menu/index.dart) 展示动作。移动端默认不提供工具条。通用显示机制仍位于 `configuration/binding/`。子树通过 `ElSelectionConfiguration` 注入自定义行为，具体分工与定制方式见 [选区行为与附属控件](configuration/README.md)。

文档和编辑器共用选择会话、边缘滚动、菜单、句柄、放大镜与工具条。文档仍由独立内容节点绘制选区，编辑器仍按连续文本行绘制色带；外观注入不会改变这两条绘制路径。

内部职责、绘制边界与生命周期约定见 [CONTRACT.md](CONTRACT.md)。目录分工和自定义注入见 [选区行为与附属控件](configuration/README.md)；历史实施与验收记录通过 Git 历史查看。

## 对象框选（实验）

```dart
final controller = ElBoxSelectionController();
SizedBox(
  width: 320, height: 240,
  child: ElBoxSelection(
    controller: controller,
    onSelectionChanged: (change) => debugPrint('选中 ${change.selectedCount} 项'),
    child: Wrap(children: [
      for (final id in ['a', 'b', 'c'])
        ElBoxSelectable(
          value: id,
          style: ElStyle(padding: EdgeInsets.all(12)),
          selectedStyle: ElStyle(bgColor: Colors.lightBlue),
          child: ElText(id),
        ),
    ]),
  ),
);
```

| API | 说明 |
| --- | --- |
| ElBoxSelectable.value | 同根内唯一稳定业务值；selectedStyle 叠加选中外观 |
| View.enabled / dragThreshold / autoScroll / selectionColor | 开关、起拖距离、边缘自动滚动、选框颜色 |
| onSelectionChanged | 差集 added / removed 与 selectedCount，不复制完整集合 |
| controller.selectedValues / selectedCount / isSelected | 读取集合、数量和单项状态 |
| select / deselect / clear / selectAll | 操作稳定对象值；全选当前根已登记对象 |

对象框选仅用于桌面鼠标实验，尚不适用于生产环境；不提供文本复制或移动端句柄。完整行为约定保留在 [CONTRACT.md](CONTRACT.md)。

## 示例入口

「核心 → Selection 选中」提供基础文本选择、多栏与留白、自定义控件、嵌套与输入框、虚拟列表和回收列表示例。 [示例页源码](../../../../../../example/lib/src/pages/core/selection/index.dart)
