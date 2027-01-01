# Div

盒模型、文本、样式、事件和语义的基础宿主。`Div`、`Text`、`Icon` 从 `package:core_widgets/cores.dart` 导入，`Event` 等事件声明从 `package:core_widgets/event.dart` 导入，`Style` 等样式声明从 `package:core_widgets/style.dart` 导入。

**先读 [DivElement：从一个 100 × 100 的盒子开始](element/README.md)。** 第一个断点放在 [createBox](element/style.dart)，这里先解析再创建渲染对象。只需要某个功能，直接看 [StyleEngin](style/engin/engin.dart)、[EventEngin](event/engin.dart) 或 [RenderDiv](render/render.dart)。

| 想追踪什么 | 源码路径 |
| --- | --- |
| 计算宽高、颜色和变体 | [样式入口](style/index.dart) → [如何读取一个字段](style/README.md) |
| 继承、按压、动画、通知谁 | [DivElement](element/element.dart) → [输入与提交](element/style.dart) |
| 盒子最后多大，为什么重绘 | [渲染入口](render/README.md) → [本地刷新](render/frame.dart) |
| 外部怎么接 | [节点示例](../../../../../../docs/lib/examples/div/element.dart) · [手工接线](../../../../../../example/lib/main_engines.dart) |

## 公开入口与内部实现

[模块入口](index.dart) 只写 `export … show`。它是本模块公开名称的唯一清单，直接转导到 [cores.dart](../../../cores.dart)。**不根据类名前缀判断是否公开**。新增声明或扩展不会自动成为包 API。

从包入口导入时，`Animation`、`Border`、`BorderSide`、`BorderStyle`、`BoxShadow`、`LinearGradient`、`Semantics`、`TextPainter` 和 `Transform` 都是本模块的类型。需要 Flutter 同名类型时，请为 Flutter 库指定前缀，例如 `import 'package:flutter/painting.dart' as flutter;`。

- [视图](div.dart) 声明 Widget，业务侧用 `Div.of(context)` 读取[样式上下文](style/context.dart)，不直接管理样式依赖。
- [样式](../../styles/style/style.dart)、[主题](style/theme_mode.dart)、[断点](style/breakpoint.dart)、[事件引擎](event/README.md)、[焦点](focus/) 和 [语义](semantics/semantics.dart) 按职责组织。Div 负责挂接和事件；来源与键盘指示由[公共焦点模块](../../foundation/focus/focus.dart)维护。
- 自绘组件可以从 [DivElement](element/element.dart) 读取 `currentStyle`、`targetStyle`、`focusNode` 和各交互状态。只订阅实际需要的信号。
- 布局参照、变量订阅、绘制控制器、内容模块和测试探针不属于应用接口。独立渲染通过 `RenderDiv.resolved` 接收首帧，之后调用 `applyStyle`。

## 内容与盒模型

```dart
Div(
  style: .new(
    width: '100%',
    padding: .all(12),
    margin: .only(bottom: 8),
    bgColor: Colors.blue,
    borderRadius: .circular(8),
    color: Colors.white,
    fontSize: 16,
  ),
  child: const Text(['状态：', Text('已保存', style: .new(fontWeight: .bold))]),
);
```

`child` 为 Widget 时直接承载；IconData 作为字体图标；Iterable 作为行内混排；其他普通值作为文本。多行布局请显式用 Column/List，不能把内容数组当成纵向布局。Expanded / Flexible / Spacer 放在 Flex 的直接槽内，Positioned 放在 Stack 的直接槽内，不能直接作为 Div.child。

### 图标与文本

`Div(child: Icons.home)` 直接按 `IconData` 排版字体图标，继承 `iconSize`、`iconColor`。`Div(child: 'mdi:home')` 只显示文字，不解析图标名，也不会联网。
使用 [Icon](../../components/basic/icon/icon.dart) 的 `Icon.iconify('mdi:home')` 加载名称图标，或用 `Icon.svg(source)` 绘制内联 SVG。`cores.dart` 提供的 `PlatformIcons.current.close` 返回 `IconData` 或 `Icon`，可直接作为 `child`，不需要再包一层。

`Icon` 负责查包、下载和后端选择；[IconEngine](icon/engine.dart) 仅接收通用的 [VectorIconSource](icon/resource.dart)。引擎与文本模块共用 `Div` 的布局、样式和绘制流程，默认绘制 `ui.Picture`，重复绘制的小尺寸单色图标则[共享透明度蒙版](icon/cache.dart)。

### 动态文本

将 `ValueListenable` 直接作为 `child`，Div 会显示它的当前值并管理订阅：

```dart
final title = ValueNotifier<String>('原来的标题');
final div = Div(
  style: .new(fontSize: 16),
  child: title,
);

// div 可以保持同一个实例；换字直接更新现有渲染对象。
title.value = '更新后的标题';
```

字符串、数字等普通值之间的通知直接调用现有文本更新入口，不触发
`DivElement.update`、`performRebuild` 或 `updateRenderObject`；
内容相等时沿用既有排版缓存。文字改变仍按需进行布局、绘制和语义更新。

值为 Widget、Iterable 或 InlineSpan 时，沿用原有内容分派并在构建阶段协调子树，
因此包含 WidgetSpan 的富文本也能正确挂载和移除。独立 IconData 保持不随文字缩放，
在图标与普通文字之间切换时会重新同步环境参数。这些结构或类别切换不承诺跳过构建。

替换来源会移除旧监听并立即读取新值；临时移出树时暂停监听，重新挂载时读取最新值，
卸载时移除监听。Div 不销毁外部来源，调用方在不再使用时负责 `dispose()`。
只订阅顶层 `child`，不会递归订阅 Iterable 或其他载荷中的 notifier。

### 可选的文本解析

应用可通过 [TextResolver.instance](text/README.md#textresolver) 为普通字符串和简单叶子
`TextSpan` 安装全局显示策略。默认关闭，不改变原始 `child`。解析结果同时影响布局、选择、复制和默认语义，
不作用于编辑器正文。不要把整个应用的文案无条件发送给远端服务。

### 局部渲染配置

`Style.options` 使用 `StyleOptions` 配置当前盒子的渲染行为。它可以和 `textOptions` 同时使用，只允许在基础样式中声明，不向后代继承。

```dart
const Div(
  style: .new(
    options: .new(pixelSnap: true, physicalPixels: true),
    border: .all(borderWidth: 1, borderColor: .new(0xffa0a0a0)),
    boxShadow: [.new(offset: .new(4, 4), spreadRadius: -2, blurRadius: 1.5)],
  ),
  child: '菜单',
)
```

`pixelSnap` 默认关闭。开启后，绘制时把盒子四边分别对齐到最近的物理像素，命中和容器语义边界跟随绘制。子内容随左上角平移，布局尺寸和文字排版保持不变。
每个启用的盒子在重绘时都需要沿祖先链换算坐标。旋转、斜切和透视变换下跳过对齐。祖先只移动已有图层时，要等下次重绘才重新对齐。

`physicalPixels` 默认关闭，可以独立于 `pixelSnap` 开启。开启后，边框宽度、轮廓宽度与偏移、盒阴影的偏移、扩散半径和模糊半径按物理像素声明。
绘制时统一除以当前设备像素比，保留布局、圆角和文字的逻辑单位。上例在无额外缩放时绘制一个物理像素宽的边框。

| 场景 | `pixelSnap` | `physicalPixels` |
| --- | --- | --- |
| Windows 125% 缩放下，菜单换个位置后边框发虚或贴边阴影忽深忽浅，装饰仍要跟随系统缩放 | 仅外框开启 | 关闭 |
| 只需固定描边宽度或阴影参数，位置已经对齐 | 关闭 | 开启 |
| 上例的桌面菜单，要求边缘清晰且描边固定为一个物理像素 | 仅外框开启 | 开启 |
| 普通内容、随系统缩放的卡片、连续平移动画 | 关闭 | 关闭 |

避免对长列表逐项对齐。父盒只会平移内容，填满父盒的子盒若也独立取整，右边或底边可能相差一个物理像素。
如果已经手动将装饰参数除以设备像素比，请保留手动换算或改用 `physicalPixels`，二者只能选一个。

密集直角列表或表格可以使用 `options: const .new(physicalPixels: true, isAntiAlias: false)`。只对本盒的纯色/渐变背景、边框与轮廓使用硬边绘制，不改变文字、图片、裁剪、阴影或子节点。圆角、斜线仍建议使用默认的抗锯齿。

多重采样下，两个还未对齐的直角面即使关闭抗锯齿也可能混色。悬停和选中行可启用 `snapDecoration: true`，只将纯色矩形、边框和轮廓的四边取整，子内容、命中区和语义仍遵循原始布局。没有底色、边框或轮廓的普通行不会为此换算坐标。带裁剪、圆角、变换或复合效果时跳过；同时启用 `pixelSnap` 时以整盒对齐为准。

### 高级文本配置

`TextOptions` 与 `StyleOptions` 放在[选项声明](../../styles/style/options.dart)中。[内部排版与绘制](text)

低频字体和段落参数统一放在 `Style.textOptions`：

```dart
Div(
  style: .new(
    fontSize: 16,
    textOptions: .new(
      locale: Locale('zh', 'CN'),
      strutStyle: StrutStyle(fontSize: 16),
      textWidthBasis: TextWidthBasis.longestLine,
    ),
  ),
  child: '高级排版配置',
);
```

`TextOptions` 收纳 `locale`、`textScaler`、`strutStyle`、`textWidthBasis`、`textHeightBehavior`、
`leadingDistribution`、`textBaseline`。所有属性只影响当前文本，不向后代继承；未声明的值由文本引擎
在消费时补齐。字体轴、字体回退、字体特性和字距支持继承和变体。系统词间距由文本引擎从 `MediaQuery` 读取。

这组配置只允许放在基础样式。状态、断点、`onSelection`、`starting` 和关键帧中的 `textOptions`
会被拒绝，也不属于 `TransitionField`。常用的颜色、字号、字重、行高、字距等仍支持变体和过渡。
`Text` 直接继承 `Div`，位置参数是正文，`Text.rich` 的位置参数是 `InlineSpan`。
两者都用 `Style` 设置盒模型和段落，可通过 `event` 处理行内点击。焦点、禁用和选中状态交给外层
`Div` 或按钮管理，文字继承外层状态样式中的字色、字重等属性。
方向先读级联的 `Style.direction`，再读 `Directionality`。未指定语言和行高行为时跟随当前环境。

```dart
const Text(
  '较长的标题',
  style: .new(fontSize: 16, lineHeight: 1.5, maxLines: 1, textOverflow: .ellipsis),
);
```

迁移时将 `TextStyle.height` 改为 `Style.lineHeight`，不要写成盒子的 `height`。
`core_widgets` 不再转导 Flutter 的 `TextStyle`。需要为原生 `TextSpan` 等指定样式时，可使用
`Style.toTextStyle(style)`，也可显式导入 `import 'package:flutter/painting.dart' as flutter show TextStyle;`。

### 嵌套文字

在 `Text` 中直接嵌套 `Text`，不需要手写 `TextSpan`：

```dart
const Text([
  '合计 ',
  Text([
    Text(42, style: .new(color: Color(0xffc23426))),
    ' 元',
  ], style: .new(fontWeight: .bold)),
  '，含运费',
]);
```

这里「42 元」加粗，只有「42」变红。整段一起换行、选中和复制；对齐、换行和最大行数由最外层
`Text` 决定。列表也可以混入 `Text.rich`、`InlineSpan` 和普通组件。普通组件及带交互、状态变体、
独立语义或监听值的内层 `Text` 保留为独立的行内组件。需要独立盒模型或排版时可显式使用 `WidgetSpan`。

### 读取文字与选区样式

在后代组件中，`Div.of(context).textStyle` 读取当前级联后的正文样式，
`Div.of(context).selectionStyle` 读取选区的 `backgroundColor` 和 `color`。
选区两种颜色分别沿祖先的 `Style.onSelection` 继承，后代可以单独覆盖其中一种。
两种读取方式都订阅相应的样式变化。

文本引擎按实际内容启用，管理自己的排版、字体监听、选区与内联子树。纯 Widget 或空内容不会创建
文本引擎或订阅文本环境；文本切回这些内容时会移除环境绑定并释放资源。仅声明可继承的文本样式也
不会让纯容器启用文本引擎。


| Style 字段 | 用途 |
| --- | --- |
| width / height、minWidth / maxWidth、minHeight / maxHeight | 尺寸和约束，尺寸支持数字、百分比及 Dimension |
| padding / margin / alignment / aspectRatio | 内外间距、内容对齐、宽高比 |
| bgColor / gradient / backgroundImage / border / borderRadius / boxShadow | 背景、边框、圆角与阴影 |
| color / fontSize / fontWeight / fontFamily / lineHeight | 文本样式；可继承字段沿 Div 链传递 |
| maxLines / textOverflow / softWrap / textAlign | 文本行数、溢出、换行和对齐 |
| iconSize / iconColor、cursor / userSelect | 图标、光标与文本选择 |
| opacity / transform / transformOrigin / clipBehavior | 透明度、变换、变换原点与裁剪 |
| filter / backdropFilter / outline / clipPath | 滤镜、背景滤镜、外轮廓与自定义裁剪 |

`style.merge(other)` 用后者的非空字段覆盖前者。clipPath 与 borderRadius 不应同时声明。

## 轮廓扩散

`Outline.align` 复用 `BorderAlign`：`outside` 全部向外（默认），`center` 内外各一半，`inside` 全部向内。三种方式都不占布局空间。

```dart
Style(
  borderRadius: .circular(12),
  onFocusWithin: .new(
    outline: Outline(
      outlineWidth: 3,
      outlineColor: Color(0xff409eff),
      align: BorderAlign.center,
    ),
  ),
)
```

`outlineOffset` 在三种方式下都以向外为正；0 表示不额外偏移。圆角跟随描边中心线调整，向内收缩时不会产生负半径。宽度与显隐过渡保持当前扩散方式，切换 `align` 时按离散值过渡。

## 分层阴影

```dart
import 'package:el_flutter/extensions.dart' show ElShadow;

Style(
  bgColor: Colors.white,
  borderRadius: .circular(16),
  boxShadow: ElShadow.mac(),
)
```

`Style.boxShadow` 接收 `List<flutter.BoxShadow>`。普通阴影用 `BoxShadow()`，内阴影用 `BoxShadow(inset: true)`，也可以混用 Flutter 原生阴影。

`ElShadow` 是扩展层的纯参数生成工具，不参与 Div 的绘制或动画。
`ElShadow.material(elevation)` 复用 Material 官方海拔阴影表，其他预设保留各自的几何参数。
各预设的 `strength` 默认为 1，只调透明度，0 返回空列表；`color` 可指定阴影颜色，未指定时使用预设默认色，不在绘制时根据背景重新着色。

业务可直接组合阴影列表：

```dart
abstract final class AppShadows {
  static List<BoxShadow> card() => const [
    BoxShadow(color: Color(0x26000000), offset: Offset(0, 6), blurRadius: 16),
    BoxShadow(color: Color(0x12000000), offset: Offset(0, 1), blurRadius: 3),
  ];
}

final cardStyle = Style(boxShadow: AppShadows.card());
```

清除阴影使用 `boxShadow: []`。多个阴影层按声明顺序绘制，新增或删除的层在插值时同时改变几何和透明度。
阴影绘制跟随实际尺寸和最终圆角，扩散采用 W3C 的小圆角连续修正规则；内阴影裁剪在盒内。

## 交互状态与主题

交互参数统一放在 `EventConfig` 中，底层按“实例 config 的字段 →
`Event.defaultConfig` 对应字段 → 属性注释中的内置默认值”读取。
字段为 null 表示继续回退，显式 false、零和空设备集合均保留自己的含义。

```dart
Event.defaultConfig = const EventConfig(doubleTapInterval: Duration(milliseconds: 300));

Div(
  event: .new(
    config: const EventConfig(doubleTapInterval: Duration(milliseconds: 250)),
    onTap: (_) {},
  ),
);
```

注册双击或三击时，单击默认等待连击判定窗口结束再派发；识别到连击会取消待执行的单击。`EventConfig(ignoreDoubleTapDelay: true)` 可让每次单击立即执行，同时保留双击、三击识别。未注册连击时，单击始终立即执行。

连击等待严格限定为当前节点的 `onTap`，祖先、后代的回调及所有其它事件均按各自规则派发。只监听连击、没有 `onTap` 的节点不产生点击等待。等待期间继续遍历当前路线，到期只调用保存的自身回调，不重新冒泡；延迟回调中的 `stopPropagation()`、`preventDefault()` 等标记不会追溯影响已派发的其它节点。即时回调及按下阶段的传播截断仍正常生效。

### 选中和禁用样式

```dart
Div(
  selected: isSelected,
  style: .new(
    padding: .all(12),
    bgColor: Colors.blue,
    onHover: .new(bgColor: Colors.indigo),
    onTap: .new(opacity: 0.7),
    onFocusVisible: .new(bgColor: Colors.deepPurple),
    onSelected: .new(
      bgColor: Colors.teal,
      onHover: .new(bgColor: Colors.green),
    ),
    onDark: .new(bgColor: Colors.blueGrey),
    onDisabled: .new(opacity: 0.4),
  ),
  event: .new(onTap: (_) {}),
  child: '交互区域',
);
```

`Div.selected` 默认为 `false`，调用方通过它控制 `Style.onSelected`。同层声明中，选中样式覆盖焦点样式，暗色与禁用样式可以继续覆盖选中样式。上例的 `onSelected.onHover` 在选中且悬停时生效。

`Style.onTap` 定义按压期间的样式，`Event.onTap` 在点击成立时调用。

指针穿透由 Flutter 的 `IgnorePointer` 控制，不参与样式继承。将它包在装饰层外；需要交互的按钮放在该层之外。动态切换使用 `IgnorePointer(ignoring: isClosing, child: panel)`，不影响排版或绘制。

禁用由 `Div(disabled: true)` 声明，直接驱动 `Style.onDisabled`，与 `selected` 一样由视图持有。修改或移除 `event` 不改变禁用状态；只有禁用样式的节点无需创建事件派发器。进入禁用时结束自身及后代进行中的交互、清除自身悬停和按压反馈，并限制焦点获取。组件的读屏状态由 `Semantics` 声明，文档选区颜色使用 `Style.onSelection`。

普通 `Div` 默认不会把按键转换为按压或点击。通过 `EventConfig.keyboardActivation` 选择策略：

| 策略 | 点击时机 |
| --- | --- |
| `.none` | 不模拟键盘点击，只派发原始按键 |
| `.enter` | Enter 或小键盘 Enter 首次按下 |
| `.space` | 空格在同一视图按下并松开 |
| `.button` | 同时支持 Enter 和空格，基础组件包的 `Button` 默认使用此策略 |

同时声明 `onTap` 和非 `.none` 的激活策略即可参与 Tab 遍历。只有主焦点节点持有按压态；激活键按下、抬起和取消分别派发 `onTapDown`、`onTapUp` 和 `onTapCancel`。Esc、失焦、禁用、卸载或切换策略都会取消在途按压。键盘与指针共用按压态，单个输入释放不会清掉另一输入仍保持的反馈。

原始按键沿渲染祖先链冒泡，`originalEvent` 保留 Flutter `KeyEvent`。冒泡结束后才沿按压路径派发点击。在 `onKeyDown` 中调用 `event.preventDefault()` 可取消本次点击，空格也可在 `onKeyUp` 中取消。长按不会重复点击；需要连发时显式声明 `onKeyRepeat`，通过 `keyRepeatInterval` 为每个物理键独立限流（默认 100ms，`Duration.zero` 不限流）。

`ThemeModeProvider` 作用域控制 onDark；当前段落的文字语言提示通过 `style.textOptions.locale` 声明。

## 主题与断点作用域

[theme_mode.dart](style/theme_mode.dart) · [breakpoint.dart](style/breakpoint.dart)

```dart
ThemeModeProvider(
  data: ThemeModeData(
    brightness: isDark ? Brightness.dark : Brightness.light,
    duration: Duration(milliseconds: 200),
  ),
  child: BreakpointProvider(
    child: Div(
      style: .new(
        padding: .all(24),
        onDark: .new(bgColor: Colors.blueGrey),
        sm: .new(padding: .all(8)),
      ),
      child: Builder(builder: (context) => Text(context.sm ? '窄布局' : '宽布局')),
    ),
  ),
);
```

明暗与断点由独立作用域注入，Div 不持有对应属性。声明了 `onDark`（含嵌套变体）或跨入局部主题的 Div 订阅最近的 `ThemeModeProvider`，没有主题作用域时跟随平台明暗。同一作用域内，其余节点沿用父级的选表结果。断点只在声明 xs 到 xl 时按所声明的档位订阅 `BreakpointProvider`。

`ThemeModeProvider` 接收 `data: ThemeModeData(...)`。明暗、时长、曲线为 null 时逐项继承祖先，根作用域默认跟随平台明暗，使用 `Duration.zero` 和 `Curves.linear`。`ThemeModeProvider.maybeOf` 读取补齐后的 `ThemeModeData` 并订阅变化，没有作用域时返回 null。等价配置不通知。作用域支持 `InheritedTheme.captureAll`，浮层保留打开位置补齐后的明暗与过渡。

明暗变化的当帧，`ThemeModeProvider.switchingOf` 返回该作用域的配置；它不登记依赖，帧末自动清除，首次挂载和只修改过渡参数都不算切换。Div 在这一帧内的样式变化统一使用作用域的时长和曲线，包括按 `ThemeModeProvider.isDark(context)` 派生样式而重建、本身未声明 onDark 的视图；普通按压等交互仍使用组件自己的 transition。

`BreakpointData` 的默认上界为 320/640/1024/1920/2560，xs 到 xl 是上界判断，小屏可同时命中多个档位。`data` 为 null 时沿用最近作用域的整组配置，声明时整组替换，不逐字段合并祖先：

- `BreakpointProvider(...)` 沿用最近作用域的宽度基准，根作用域使用窗口宽度（`MediaQuery.sizeOf`）。在容器作用域内嵌套它，可以只替换上界、继续按容器宽度判断。
- `BreakpointProvider.container(...)` 以自身布局约束的最大宽度为基准，供容器查询使用。它需要有限的布局宽度，内部使用 `LayoutBuilder`，不能放在需要固有尺寸或 dry layout 的父级中。

宽度单独注入，连续改宽只通知嵌套作用域；后代按档位订阅，只有所读档位的判断结果变化才通知，等价配置不触发通知。`BreakpointProvider.matchOf(context, mask)` 一次登记 `xsBit` 到 `xlBit` 中的多个档位并返回命中位，Div 用它按样式变体掩码订阅。没有断点作用域时按窗口宽度和默认上界判断，读者会随窗口尺寸重建；应用根部应注入 `BreakpointProvider`。

## 状态读取

`Div.of(context)` 读取最近的祖先 Div，访问哪项就订阅哪项。例如，`Div.of(context).hasTap` 在指针或键盘按压期间为 `true`。

可读取的状态包括 `hasHover`、`hasTap`、`hasFocus`、`hasFocusWithin`、`hasFocusVisible`、`isSelected`、`isDisabled`。`hasFocus` 只表示自身拥有主焦点，`hasFocusWithin` 也包含后代持有焦点的情况。

需要读取当前视图时，在它的 `Builder` 后代中调用。可能没有祖先 Div 时使用 `Div.maybeOf(context)`。明暗与断点通过 `ThemeModeProvider.isDark(context)`、`ThemeModeProvider.maybeOf`、`context.sm` 或 `BreakpointProvider.matchOf` 读取。

## 样式工具与解析结果

解析完整结果使用 [StyleEngin](style/engin/README.md)，而以下 `Style` 静态方法只回答局部问题：

```dart
Style.hasFocusStyle(style);         // 样式或嵌套变体声明了 onFocus / onFocusVisible
Style.resolveLength('50%', extent); // 数字或百分比换算成逻辑像素，auto 与无效值返回 null
Style.toTextStyle(style);           // 自身声明的文字字段转为 TextStyle，不含继承值
```

普通组件在 `DivElement.currentStyle` 读取 `ResolvedStyle`；手工盒子对应 `RenderDiv.committedResolvedStyle`：

- `textStyle` 是后代共享的 Flutter `TextStyle`，`textAlign` 单独继承。当前节点的文字装饰、背景和高级选项由 `effectiveTextStyle()` 合入。
- `softWrap`、`textOverflow`、`maxLines`、`textDecorationLine` 和 `textBackgroundColor` 仅作用于当前节点。
- `inheritedBox` 保存方向、光标、命中和图标设置，`vars` 是合并后的只读变量表，`box` 保存盒模型与装饰。长度字段使用 `Dimension`，可用 `resolve(available)` 折算为像素。

```dart
final node = tester.element<DivElement>(find.byType(Div));
expect(node.currentStyle.box.bgColor, color);
expect(node.renderObject.committedResolvedStyle, same(node.currentStyle));
```

## 变量继承

### 组件主题

Core 通过 `Div.style.vars` 提供局部变量。以下示例在 `main()` 选择 Android 实现，再通过 `App.style` 覆盖应用的主色、文字色和选区样式。

```dart
Components.instance = const AndroidComponents();
runApp(App(
  style: const .new(
    vars: {ThemeType.primary: Color(0xff1677ff), Tokens.text: Style(color: .new(0xff242424))},
    onDark: .new(vars: {Tokens.text: Style(color: .new(0xffeeeeee))}),
    onSelection: .new(bgColor: .new(0xff3367d1), color: .new(0xffffffff)),
  ),
  child: const MyApp(),
));
```

- `App` 将 `Components.instance.style.merge(style)` 应用到根 Div。基础样式和 `onDark` 分别合并；暗色下，预设已有的 `onDark` 仍优先于基础声明。要同时改两种模式，请分别覆盖对应的键。
- 根节点将 `Tokens.text` 中的 `Style` 作为文字和图标的默认样式，用 `Tokens.bgColor` 补齐背景色。同层显式样式优先，不反向改写主题变量。
- `textColor` 和 `iconColor` 分别读取 `Tokens.text` 的 `color` 和 `iconColor`，缺少对应颜色时会报错。
- 后代通过 `Div.of(context)` 读取当前作用域的值。`primary`、`dividerColor` 和 `getColor(key)` 只订阅所需的键。颜色由 `App` 或祖先 `Div` 的 `style.vars` 提供，缺少所读的颜色时会触发断言。
- 卡片等容器可用 `vars` 向内部提供 `Tokens.currentColor` 和 `Tokens.currentBgColor`。`currentColor`、`currentBgColor` 缺省时分别跟随 `textColor`、`bgColor`，不会把局部表面色当成全局颜色。

### 自定义变量

```dart
Div(
  style: .new(
    vars: {'primary': Colors.blue},
    onDark: .new(vars: {'primary': Colors.green}),
  ),
  child: Builder(builder: (context) {
    final primary = Div.of(context).getVar<Color>('primary');
    return Text('继承变量', style: .new(color: primary));
  }),
);
```

每个节点都继承亮、暗两套变量。普通声明作用于两表，路径含 `onDark` 的声明只作用于暗表。两表都遵循当前交互、断点和嵌套优先级。局部主题切换时不需要重新声明祖先的变量。

```dart
final div = Div.of(context);
final current = div.getVar<Color>(Tokens.bgColor);
final light = div.getVar<Color>(Tokens.bgColor, brightness: .light);
final dark = div.getVar<Color>(Tokens.bgColor, brightness: .dark);
final opposite = div.getVar<Color>(Tokens.bgColor, reverse: true);
```

`Div.of(context)` 默认跟随当前主题。要让多个 getter 读取同一张表，可写 `final night = Div.of(context, brightness: .dark);`。此时 `night.brightness` 是暗色，`night.primaryTextColor` 从暗表读取前景、背景及其回退值，不改变页面主题。

`getVar` 的 `brightness` 只指定本次读取的表；`reverse: true` 读取默认表的另一张表，不对颜色做运算。两者不能在同一次 `getVar` 调用中同时指定。即使页面是亮色，只改暗表也会通知读到变化值的暗表读者。

`vars` 是 `Map<Object, Object>`，key 可以是字符串、枚举、类型或自定义对象，按 Map 的相等规则识别。`Style.merge`、父子继承与命中的变体遵循相同规则。同一键的值是同类型的 `ElMergeModel` 时逐字段合并，其他值由后声明的一侧覆盖。

例如用类型作键，子层只调整双击等待，保留父层的长按时长。

```dart
const parent = Style(vars: {
  EventConfig: EventConfig(longPressDelay: Duration(milliseconds: 400)),
});
const child = Style(vars: {
  EventConfig: EventConfig(ignoreDoubleTapDelay: true),
});
final config = parent.merge(child).vars![EventConfig] as EventConfig;
```

框架按键浅比较变量表。相同实例可直接复用，其他值须运行时类型相同且 `==` 成立。原生端从 `300` 改为 `300.0` 会更新缓存并通知该键的读者。按 `double` 读取时的转换只影响返回值。普通 List、Map、Set 作为变量值时沿用自身的相等规则，更新内容时请换用新实例。

后代通过 `Div.of(context).getVar<EventConfig>(EventConfig)` 读取并订阅该键。有效值变化才通知当前读取者，未定义时返回 null。按 `double` 读取时允许 `int`，其他类型不匹配时抛出 `TypeError`，不会使用默认值。仅调用 `Div.of(context)` 不登记依赖。声明后的 Map 应保持不变，通过新样式更新变量。

样式与变量只沿 Element 树上的 Div 继承。独立的 `OverlayEntry` 或对话框按实际挂载位置查找祖先，`InheritedTheme.captureAll` 不会把打开位置的 Div 带过去。

一次构建要读取多项时，先写 `final div = Div.of(context);`，再访问 `div.primary`、`div.hasHover` 等。每次调用入口都会定位祖先，同一份 `StyleContext` 复用已找到的节点，读取的仍是最新值。不要跨换父或卸载保存它。祖先可能没有 Div 时用 `Div.maybeOf(context)`。

普通回调读取不会撤销已有构建订阅；变量源通知重建时重新收集依赖，如果组件先因其他原因重建并停止读取某个变量，该变量首次变化可能多触发一次校准构建，随后不再保留已弃用的键。

## 过渡与入场

```dart
final expanded = ValueNotifier(false);
ValueListenableBuilder<bool>(
  valueListenable: expanded,
  builder: (_, value, _) => Div(
    style: .new(
      width: value ? 200 : 100,
      height: 40,
      bgColor: Colors.blue,
      opacity: 1,
      transition: [.all(.new(milliseconds: 200))],
      starting: .new(opacity: 0),
    ),
    child: '尺寸过渡',
  ),
);
```

事件中修改 `expanded.value`，外部持有的 notifier 在卸载时 dispose。`Style.transition` 接收 `TransitionStyle` 列表，`starting` 定义入场起始样式；关键帧动画使用 `Style.animation`。

要等离场完成再移除内容，用 [Transition](transition.dart) 包裹子树并切换 `show`。在 `onAfterLeave` 中移除浮层，不要在请求关闭时直接移除整个组件。

## 事件、焦点与语义

```dart
final focus = FocusNode();
Div(
  focusNode: focus,
  event: .new(
    onTap: (event) { event.stopPropagation(); },
    onLongPress: (_) { debugPrint('长按'); },
  ),
  semantics: .new(label: '详情区域', container: true),
  child: '长按查看详情',
);
```

普通回调的参数类型由回调名决定。只需要控制传播、默认动作或焦点时，可以用 `EventDetails` 接收多种事件。需要具体数据时，让 Dart 推断参数类型，或显式声明对应的子类。

| 事件组 | 常用入口 | 参数类型 | 常用数据 |
| --- | --- | --- | --- |
| 指针 | `onPointerDown`、`onPointerMove`、`onPointerSignal`、进入与离开 | `PointerEventDetails` | `pointerEvent`、`localPosition`、`delta` |
| 触控板 | `onPointerPanZoomUpdate` | `PanZoomEventDetails` | `delta`、`scale`、`rotation` |
| 点击 | `onTapDown`、`onTapUp`、`onTap`、连击及侧键 | `TapEventDetails` | `tapCount`、`pointerEvent`、`keyEvent` |
| 长按 | `onLongPress` | `LongPressEventDetails` | 按下时的指针与位置 |
| 拖拽 | `onDragDown`、`onDragStart`、`onDragUpdate`、`onDragEnd` 及轴向回调 | `DragEventDetails` | `dragOffset`、`dragAxis`、`remainingDelta`、`velocity` |
| 缩放与旋转 | `onScaleStart`、`onScaleUpdate`、`onScaleEnd`、`onRotationUpdate` | `ScaleEventDetails` | 触点焦点、`scale`、`rotation`、`logScaleVelocity` |
| 键盘 | `onKeyDown`、`onKeyRepeat`、`onKeyUp` | `KeyEventDetails` | `logicalKey`、`physicalKey`、`character` |
| 焦点 | `onFocus`、`onBlur` | `FocusEventDetails` | `focusReason`、`localPosition` |

例如，原来在 `onTap` 中读取的 `event.logicalKey` 改为 `event.keyEvent?.logicalKey`。点击和长按共用的位置处理函数可以接收 `GestureDetails`。需要单独保存回调时可以声明 `EventHandler<TapEventDetails>`。

普通事件默认从内向外冒泡。先派发原始指针，主键再依次建立拖拽、点击与缩放候选。右键、中键、前进和后退键各有独立的按下、抬起和点击，不激活主键按压样式。鼠标进入和离开只通知这次实际跨越边界的节点。键盘和焦点沿渲染祖先链派发，激活键的 TapDown / Up 也会冒泡，只有主焦点节点持有键盘按压态。

| 调用 `event.stopPropagation()` 的位置 | 对外层的影响 |
| --- | --- |
| `onPointerDown` | 不再接收这次指针的后续输入和派生手势 |
| `onPointerMove` | 跳过这次移动及其派生的边界判断、起拖、拖动和缩放更新，下次移动可继续 |
| `onPointerUp` | 收不到本次抬起和派生的点击、拖拽结束、缩放结束。已参与的节点按需收到取消 |
| `onTapDown` 或对应鼠标按键的 Down | 不参与本次对应按键的点击。主键还会阻止外层进入按压、连击和长按，拖拽仍可用 |
| `onTapUp` 或对应鼠标按键的 Up | 收不到本次抬起和后续点击。已派发的按下不受影响 |
| `onTap` 或对应鼠标按键的点击 | 仅截断最终点击，已派发的抬起不受影响 |
| `onDoubleTapDown` / `onTripleTapDown` | 收不到本次对应的双击或三击 |
| `onDragDown` / `onDragStart` | 不再参与本次拖拽，点击仍按自身规则判断 |
| `onScaleStart` | 退出本轮缩放。双指缩放默认允许祖先同时接收缩放，仍会与拖拽竞争 |
| 手势更新回调 | 只截断本次同类更新，缩放和旋转分别控制 |
| `onDragEnd` / `onScaleEnd` | 已开始的外层手势分别收到 `onDragCancel` / `onScaleCancel`，不会正常提交 |

**取消通知不能截断。** 每个需要取消的参与者独立收到一次对应通知。取消回调直接接收 Flutter 输入，没有 `stopPropagation()`。

- `onPointerCancel` 接收 `PointerCancelEvent`。设备移除或节点提前退出时会补发取消。
- `onTapCancel` 接收 `PointerEvent?`。例如鼠标移出时可以检查 `event is PointerMoveEvent`，键盘激活取消时为 `null`。
- 拖拽和缩放取消接收触发取消的 `PointerEvent`。需要累计位移时，在 `onDragUpdate` 保存 `dragOffset`。

需要释放监听、清理临时状态的组件应同时处理 End 和 Cancel，把提交逻辑留在 End。独占手势可在 Down 或 Start 截断。嵌套右键菜单在内层 `onSecondaryTapDown` 接管，避免外层菜单先打开。`preventDefault()` 只拒绝默认动作，`eagerGesture()` 用于认领指针。

子控件的点击默认向外冒泡。需要独立操作时，用 `StopPropagation` 包裹子控件。

```dart
Div(
  event: .new(onTap: (_) => openDetail()),
  child: StopPropagation(
    child: Div(event: .new(onTap: (_) => toggleFavorite()), child: '收藏'),
  ),
);
```

`StopPropagation` 在 `onTapDown` 调用 `event.stopPropagation()`。外层仍接收原始指针和拖拽，不会因本次主键按下激活 `Style.onTap`。仅声明按压样式的节点也遵守传播范围，无需注册点击回调。

Web 上，命中路径中的 `onSecondaryTapDown`、`onSecondaryTapUp` 或 `onSecondaryTap` 接管当前右键时，会取消这次浏览器原生菜单。没有有效右键监听的区域由浏览器处理。

`onTapUp` 表示点击候选收到配对释放，移出边界后仍可能收到。物理释放用 `onPointerUp`，确认点击用 `onTap`。同一次松手同时产生连击和即时单击时，先派发双击或三击，最后派发 `onTap`。延迟等待连击的 `onTap` 无法撤回已派发的祖先事件。`EventConfig` 可调整移动容差和长按、连击、拖动参数。

[`Style.onTap` 反馈](event/tap/feedback.dart)由引擎自动管理，不需要子项配置。静止列表立即响应；滑行尾段按停时暂存反馈，确认轻点才点亮。成功的触摸点击即使同帧松手，[样式时间线](element/timeline.dart)仍让各按压过渡达到 70% 的缓动进度再退出，不延后业务回调。拖动或取消不补足进度。没有过渡的离散样式沿用短暂显示；鼠标、笔、键盘和已接管的滑选跟随实际按压。

`EventConfig(longPressDevices: {.touch, .stylus})` 只为手指和触控笔识别长按，同一节点的鼠标点击仍然有效。未设置时沿用全局配置，默认允许全部设备，空集合禁用长按。若节点只监听长按，提前松手时外层 Flutter 点击识别器仍可完成点击。

`longPressCancelDistance` 控制长按识别前允许偏离按下位置的距离，默认使用 `kTouchSlop`。移出容差后即使移回也不会恢复长按，点击仍按 `tapCancelDistance` 判断。嵌套节点显式设置不同的 `longPressDelay` 时，最先满足延迟的候选优先。延迟相同或外层未指定延迟时，长按仍由内向外冒泡。

声明 `onFocus`、`onFocusVisible` 样式、自动聚焦或支持键盘激活的点击行为时，Div 按需创建焦点节点。显式传入的 `focusNode` 仍由调用方释放。仅声明 `onFocusWithin` 的容器跟踪后代而不加入遍历；只监听冒泡的按键不会创建焦点节点。原生 `Focus` 后代也会计入 `focusWithin`，中间的 `FocusScope` 和 `ExcludeFocus` 仍然生效。

```dart
Div(
  style: .new(onFocus: .new(bgColor: Color(0xffffffff))),
  event: .new(
    onPointerEnter: (e) => e.requestFocus(),
    onPointerExit: (e) => e.unfocus(),
  ),
  child: '刷新',
);
```

在同步回调中，`e.hasPrimaryFocus` 表示当前接收事件的视图自身持有主焦点，`e.hasFocus` 也包含后代持焦的情况。事件冒泡时，两者随接收者切换。`e.nextFocus()` 和 `e.previousFocus()` 按 Flutter 的遍历策略移动焦点。没有焦点节点或回调已结束时，查询和遍历返回 `false`，请求和释放焦点不生效。Flutter 异步提交焦点变更，可在 `onFocus` 和 `onBlur` 中观察结果。

`autofocus: true` 向最近的 Flutter FocusScope 登记一次。作用域已有焦点时不抢焦点，多个节点按登记顺序处理，初始禁用时延后到启用再登记，移入新作用域时重新登记。自动聚焦本身不会触发点击或添加按钮语义。

**跨组件换焦。** 从 `package:core_widgets/foundation.dart` 导入 `FocusUtil` 和 `FocusReason`。同一次显式换焦的 `onBlur` 和 `onFocus` 共享 `FocusReason`，不需要手动写入或消费标记。原生键盘遍历根据仍按下的导航键推断来源；异步操作应在发起时记下来源并显式传递。

```dart
// 方向键展开菜单后，等目标挂载再交接；此时按键可能已松开。
if (FocusUtil.canRestoreFocus(item)) {
  FocusUtil.requestFocus(item, reason: .keyboard, ensureVisible: true);
}

// 关闭浮层并沿 Flutter 的作用域历史恢复焦点。
FocusUtil.unfocus(item, reason: .lifecycle, disposition: .previouslyFocusedChild);
```

默认沿用 Flutter 的异步提交，不强制滚动。仅在确实需要立即读取结果时使用 `immediate: true`；构建、布局、绘制期间仍异步提交。`canRestoreFocus` 排除禁用、未挂载和 Offstage 节点，不要求已在视口内。`ensureVisible` 也可单独调用。

**键盘指示。** 只有键盘来源点亮 `onFocusVisible`。指针按下会收起所在 View 的指示，不会主动移走主焦点。Div 子树读取 `Div.of(context).hasFocusVisible`；使用原生 `Focus` 的状态对象可持有 `FocusVisibility(node)`，按 `ValueListenable<bool>` 订阅。换绑或卸载时释放观察器，节点仍由原宿主管理。

`Semantics` 声明标签、角色、状态和动作。静态声明可以直接放在 `const Div` 中，例如 `const Div(semantics: .new(label: '提交', button: true), child: '提交')`。便利参数与完整的 `properties` 互斥，后者也支持常量。动态状态和闭包按普通构造传入即可。

`const Semantics(container: true, explicitChildNodes: true)` 可建立保留后代节点的区域容器。

模态内容用 `Semantics(blockPreviousSemantics: blocked)` 动态屏蔽同一边界内先绘制的兄弟语义。关闭时也显式传入 `false`，使阻断宿主与内容边界保持稳定，切换不会重挂子组件；普通语义声明沿用原有渲染结构。

## 按改动选测试

在 `packages/core_widgets` 运行。日常只选相关入口；改动共享内核后再跑全包。

```powershell
# 常用视图行为：焦点、选中、禁用、事件穿透和载荷更新
flutter test --no-pub test/src/cores/div/core_test.dart
# 单独检查拖动时的光标锁定
flutter test --no-pub test/src/cores/div/event/drag_test.dart --plain-name drag_pointer_lock
# 盒模型、约束与固有尺寸
flutter test --no-pub test/src/cores/div/render/layout_test.dart
```

[测试目录](../../../../test/src/cores/div/)按主题组织。`*_test.dart` 是自动发现的入口，同组用例共享一次启动。
新增同类用例放进已注册的文件；拆出新文件时用 `group('文件名', 模块.main)` 在入口注册，保证各组的初始化和清理互不影响。
需要自己创建 Flutter 绑定的测试保留独立入口。

## 首次挂载和更新的成本

- 空盒只有组件和唯一渲染盒；没有事件、按压或焦点需求就不启动派发器。没有动画、状态读者、变量读者时，不为它们创建常驻对象。
- 固定像素空盒与简单正文走 [`_layoutSimpleLeaf`](render/render.dart)。纯色矩形直接绘制。装饰控制器、选区参与者、阴影与滤镜资源均按需创建。
- 文字需要真实排版和可取消的环境订阅。每个自绘文本使用一份 [TextEngine](text/engine.dart)，同一个[环境节点](text/binding.dart)可管理行内占位，并不为每个字形建节点。阅读入口：[普通字符串从挂载到绘制](text/README.md)。
- 更新时才比较字段组。只换背景不重排；变量更新不走绘制路径；动画只改本帧采样的字段。测试分别检查[本地失效](../../../../test/src/cores/div/render/frame.dart)、[继承](../../../../test/src/cores/div/element/inheritance.dart)和[时钟](../../../../test/src/cores/div/style/internal/animation/snapshot_test.dart)。
- 对比官方只看同一轮从空占位挂载 100 行的相对耗时：[示例](../../../../../../docs/docs/div/performance.md)。[结构检查](../../../../../benchmarks/test/src/cores/div/first_mount/matrix_test.dart)验证工作量，不是耗时或 AOT 达标证明。
