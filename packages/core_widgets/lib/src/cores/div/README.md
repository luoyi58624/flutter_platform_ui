# Div

盒模型、文本、样式、事件和语义的基础宿主。`Div`、`Text`、`Icon` 从 `package:core_widgets/cores.dart` 导入，`Event` 等事件声明从 `package:core_widgets/event.dart` 导入，`Style` 等样式声明从 `package:core_widgets/style.dart` 导入。

**想单独算样式、接事件或渲染盒子？** 先看 [三个独立入口](style/engin/README.md)。普通 Div 如何把它们接在一起，见[组合层导读](style/README.md)。

## 公开入口与内部实现

[模块入口](index.dart) 只写 `export … show`。它是本模块公开名称的唯一清单，直接转导到 [cores.dart](../../../cores.dart)。**不根据类名前缀判断是否公开**。新增声明或扩展不会自动成为包 API。

从包入口导入时，`Animation`、`Border`、`BorderSide`、`BorderStyle`、`BoxShadow`、`LinearGradient`、`Semantics`、`TextPainter` 和 `Transform` 都是本模块的类型。需要 Flutter 同名类型时，请为 Flutter 库指定前缀，例如 `import 'package:flutter/painting.dart' as flutter;`。

- [视图](div.dart) 声明 Widget，业务侧用 `Div.of(context)` 读取[样式上下文](style/context.dart)，不直接管理样式依赖。
- [样式](../../styles/style/style.dart)、[主题](style/theme_mode.dart)、[断点](style/breakpoint.dart)、[事件引擎](event/README.md)、[焦点](focus/) 和 [语义](semantics/semantics.dart) 按职责组织。Div 负责挂接和事件；来源与键盘指示由[公共焦点模块](../../foundation/focus/focus.dart)维护。
- 自绘组件通过 [DivRenderObserver](render/observer.dart) 观察样式和交互。需要读取渲染结果时使用 `RenderDiv.committedResolvedStyle`。
- Element、布局参照、变量订阅、绘制控制器和测试探针属于实现细节。同库使用的实现以 `_` 开头；跨库协作直接导入定义文件，不通过公开入口转发。测试专用的渲染扩展只在测试中导入。

## 内容与盒模型

```dart
Div(
  style: Style(
    width: '100%',
    padding: EdgeInsets.all(12),
    margin: EdgeInsets.only(bottom: 8),
    bgColor: Colors.blue,
    borderRadius: BorderRadius.circular(8),
    color: Colors.white,
    fontSize: 16,
  ),
  child: const Text(['状态：', Text('已保存', style: Style(fontWeight: .bold))]),
);
```

`child` 为 Widget 时直接承载；IconData 作为字体图标；Iterable 作为行内混排；其他普通值作为文本。多行布局请显式用 Column/List，不能把内容数组当成纵向布局。Expanded / Flexible / Spacer 放在 Flex 的直接槽内，Positioned 放在 Stack 的直接槽内，不能直接作为 Div.child。

### 图标与文本

`Div(child: Icons.home)` 直接按 `IconData` 排版字体图标，继承 `iconSize`、`iconColor`。`Div(child: 'mdi:home')` 只显示文字，不解析图标名，也不会联网。
使用 [Icon](../icon/icon.dart) 的 `Icon.iconify('mdi:home')` 加载名称图标，或用 `Icon.svg(source)` 绘制内联 SVG。`cores.dart` 提供的 `PlatformIcons.current.close` 返回 `IconData` 或 `Icon`，可直接作为 `child`，不需要再包一层。

`Icon` 负责查包、下载和后端选择；[IconEngine](icon/engine.dart) 仅接收通用的 [VectorIconSource](icon/resource.dart)。引擎与文本模块共用 `Div` 的布局、样式和绘制流程，默认绘制 `ui.Picture`，重复绘制的小尺寸单色图标则[共享透明度蒙版](icon/cache.dart)。

### 动态文本

将 `ValueListenable` 直接作为 `child`，Div 会显示它的当前值并管理订阅：

```dart
final title = ValueNotifier<String>('原来的标题');
final div = Div(
  style: Style(fontSize: 16),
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

应用可通过 [TextResolver.instance](text/README.md#eltextresolver) 为普通字符串和简单叶子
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

`repaintBoundary`、`filterQuality`、`transformHitTests`、`ignoreSemantics` 是预留字段，目前只支持声明、复制与合并。

### 高级文本配置

`TextOptions` 与 `StyleOptions` 放在[选项声明](../../styles/style/options.dart)中。[内部排版与绘制](text)

低频字体和段落参数统一放在 `Style.textOptions`：

```dart
Div(
  style: Style(
    fontSize: 16,
    textOptions: TextOptions(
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
在消费时补齐。字体轴、字体回退、字体特性和单词间距保留在 Style，沿用原来的继承和变体规则。

这组配置只允许放在基础样式。状态、断点、`onSelection`、`starting` 和关键帧中的 `textOptions`
会被拒绝，也不属于 `TransitionField`。常用的颜色、字号、字重、行高、字距等仍支持变体和过渡。
`Text` 直接继承 `Div`，位置参数是正文，`Text.rich` 的位置参数是 `InlineSpan`。
两者都用 `Style` 设置盒模型和段落，可通过 `event` 处理行内点击。焦点、禁用和选中状态交给外层
`Div` 或按钮管理，文字继承外层状态样式中的字色、字重等属性。
方向先读级联的 `Style.direction`，再读 `Directionality`。未指定语言和行高行为时跟随当前环境。

```dart
const Text(
  '较长的标题',
  style: Style(fontSize: 16, lineHeight: 1.5, maxLines: 1, textOverflow: .ellipsis),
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
    Text(42, style: Style(color: Color(0xffc23426))),
    ' 元',
  ], style: Style(fontWeight: .bold)),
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
| iconSize / iconColor、cursor / pointerEvents / userSelect | 图标、光标、命中与文本选择 |
| opacity / transform / transformOrigin / clipBehavior | 透明度、变换、变换原点与裁剪 |
| filter / backdropFilter / outline / clipPath | 滤镜、背景滤镜、外轮廓与自定义裁剪 |

`style.merge(other)` 用后者的非空字段覆盖前者。clipPath 与 borderRadius 不应同时声明。

## 轮廓扩散

`Outline.align` 复用 `BorderAlign`：`outside` 全部向外（默认），`center` 内外各一半，`inside` 全部向内。三种方式都不占布局空间。

```dart
Style(
  borderRadius: BorderRadius.circular(12),
  onFocusWithin: Style(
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
  borderRadius: BorderRadius.circular(16),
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
  event: Event(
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
  style: Style(
    padding: EdgeInsets.all(12),
    bgColor: Colors.blue,
    onHover: Style(bgColor: Colors.indigo),
    onTap: Style(opacity: 0.7),
    onFocusVisible: Style(bgColor: Colors.deepPurple),
    onSelected: Style(
      bgColor: Colors.teal,
      onHover: Style(bgColor: Colors.green),
    ),
    onDark: Style(bgColor: Colors.blueGrey),
    onDisabled: Style(opacity: 0.4),
  ),
  event: Event(onTap: (_) {}),
  child: '交互区域',
);
```

`Div.selected` 默认为 `false`，调用方通过它控制 `Style.onSelected`。同层声明中，选中样式覆盖焦点样式，暗色与禁用样式可以继续覆盖选中样式。上例的 `onSelected.onHover` 在选中且悬停时生效。

`Style.onTap` 定义按压期间的样式，`Event.onTap` 在点击成立时调用。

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
      style: Style(
        padding: EdgeInsets.all(24),
        onDark: Style(bgColor: Colors.blueGrey),
        sm: Style(padding: EdgeInsets.all(8)),
      ),
      child: Builder(builder: (context) => Text(context.sm ? '窄布局' : '宽布局')),
    ),
  ),
);
```

明暗与断点由独立作用域注入，Div 不持有对应属性。Div 只在样式（含嵌套变体）声明 onDark 时订阅最近的 `ThemeModeProvider`，没有主题作用域时跟随平台明暗；只在声明 xs 到 xl 时按所声明的档位订阅 `BreakpointProvider`。未声明这些变体的视图不登记依赖，切换主题或改变窗口宽度时不会被触碰。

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

从 `RenderDiv.committedResolvedStyle` 读取 `ResolvedStyle`：

- `textStyle` 是后代共享的 Flutter `TextStyle`，`textAlign` 单独继承。当前节点的文字装饰、背景和高级选项由 `effectiveTextStyle()` 合入。
- `softWrap`、`textOverflow`、`maxLines`、`textDecorationLine` 和 `textBackgroundColor` 仅作用于当前节点。
- `inheritedBox` 保存方向、光标、命中和图标设置，`inheritedVars` 保存有效变量，`box` 保存盒模型与装饰。长度字段使用 `Dimension`，可用 `resolve(available)` 折算为像素。

```dart
final render = tester.renderObject<RenderDiv>(find.byType(Div));
expect(render.committedResolvedStyle.box.bgColor, color);
```

## 变量继承

### 组件主题

Core 通过 `Div.style.vars` 提供局部变量，不依赖主题库。以下示例使用 `cores.dart` 的语义色和 `package:material2_ui/material2_ui.dart` 的 `Material2Root`。它按 `Style.merge` 合并 `theme` 和 `style` 后交给根 Div。

```dart
Material2Root(
  style: const Style(
    vars: {ThemeType.primary: Color(0xff1677ff), Tokens.textColor: Color(0xff242424)},
    onDark: Style(vars: {Tokens.textColor: Color(0xffeeeeee)}),
    onSelection: Style(bgColor: Color(0xff3367d1), color: Color(0xffffffff)),
  ),
  child: Builder(builder: (context) {
    final theme = Div.of(context);
    return Div(style: Style(color: theme.primary, bgColor: theme.cardColor), child: '标题');
  }),
);
```

- 品牌预设可通过 `Material2Root(theme: ..., child: ...)` 传入。基础样式和 `onDark` 分别合并；暗色下，预设已有的 `onDark` 仍优先于基础声明。要同时改两种模式，请分别覆盖对应的键。
- 根节点用 `Tokens.textColor`、`Tokens.iconColor`、`Tokens.bgColor` 补齐对应层的 `color`、`iconColor`、`bgColor`。同层显式颜色优先，不反向改写主题变量。
- 后代通过 `Div.of(context)` 读取当前作用域的值，而不是直接查预设的变量表。`primary`、`dividerColor`、`getThemeColor(type)` 等只订阅所需的键；有 `Div` 但没有组件预设时，缺省颜色使用中性配色。
- 卡片等容器可用 `vars` 向内部提供 `Tokens.currentColor` 和 `Tokens.currentBgColor`。`currentColor`、`currentBgColor` 缺省时分别跟随 `textColor`、`bgColor`，不会把局部表面色当成全局颜色。

### 自定义变量

```dart
Div(
  style: Style(
    vars: {'primary': Colors.blue},
    onDark: Style(vars: {'primary': Colors.green}),
  ),
  child: Builder(builder: (context) {
    final primary = Div.of(context).getVar<Color>('primary');
    return Text('继承变量', style: Style(color: primary));
  }),
);
```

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

`StyleContext` 是 `BuildContext` 的扩展类型，不创建额外包装对象，也不缓存宿主。仅 Debug 下 `Div.of` 检查祖先是否存在；需要处理无宿主的场景请用 `Div.maybeOf`。保留 `StyleContext` 静态类型即可使用原有 getter、方法和扩展。运行时身份和类型是原始 context，不要依赖独立对象身份、`is StyleContext` 来判断有没有宿主或通过 `dynamic` 读样式。

普通回调读取不会撤销已有构建订阅；变量源通知重建时重新收集依赖，如果组件先因其他原因重建并停止读取某个变量，该变量首次变化可能多触发一次校准构建，随后不再保留已弃用的键。

## 过渡与入场

```dart
final expanded = ValueNotifier(false);
ValueListenableBuilder<bool>(
  valueListenable: expanded,
  builder: (_, value, _) => Div(
    style: Style(
      width: value ? 200 : 100,
      height: 40,
      bgColor: Colors.blue,
      transition: [Transition.all(Duration(milliseconds: 200))],
      starting: Style(opacity: 0),
    ),
    child: '尺寸过渡',
  ),
);
```

事件中修改 expanded.value，外部持有的 notifier 在卸载时 dispose。transition 为样式变化定义过渡，starting 定义入场起始样式；重复关键帧动画使用 animation / Animation。

## 事件、焦点与语义

```dart
final focus = FocusNode();
Div(
  focusNode: focus,
  event: Event(
    onTap: (event) { event.stopPropagation(); },
    onLongPress: (_) { debugPrint('长按'); },
  ),
  semantics: Semantics(label: '详情区域', container: true),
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
  event: Event(onTap: (_) => openDetail()),
  child: StopPropagation(
    child: Div(event: Event(onTap: (_) => toggleFavorite()), child: '收藏'),
  ),
);
```

`StopPropagation` 在 `onTapDown` 调用 `event.stopPropagation()`。外层仍接收原始指针和拖拽，不会因本次主键按下激活 `Style.onTap`。仅声明按压样式的节点也遵守传播范围，无需注册点击回调。

Web 上，命中路径中的 `onSecondaryTapDown`、`onSecondaryTapUp` 或 `onSecondaryTap` 接管当前右键时，会取消这次浏览器原生菜单。没有有效右键监听的区域由浏览器处理。

`onTapUp` 表示点击候选收到配对释放，移出边界后仍可能收到。物理释放用 `onPointerUp`，确认点击用 `onTap`。同一次松手同时产生连击和即时单击时，先派发双击或三击，最后派发 `onTap`。延迟等待连击的 `onTap` 无法撤回已派发的祖先事件。`EventConfig` 可调整移动容差、按压反馈和长按、连击、拖动参数。

`EventConfig(longPressDevices: {.touch, .stylus})` 只为手指和触控笔识别长按，同一节点的鼠标点击仍然有效。未设置时沿用全局配置，默认允许全部设备，空集合禁用长按。若节点只监听长按，提前松手时外层 Flutter 点击识别器仍可完成点击。

`longPressCancelDistance` 控制长按识别前允许偏离按下位置的距离，默认使用 `kTouchSlop`。移出容差后即使移回也不会恢复长按，点击仍按 `tapCancelDistance` 判断。嵌套节点显式设置不同的 `longPressDelay` 时，最先满足延迟的候选优先。延迟相同或外层未指定延迟时，长按仍由内向外冒泡。

声明 `onFocus`、`onFocusVisible` 样式、自动聚焦或支持键盘激活的点击行为时，Div 按需创建焦点节点。显式传入的 `focusNode` 仍由调用方释放。仅声明 `onFocusWithin` 的容器跟踪后代而不加入遍历；只监听冒泡的按键不会创建焦点节点。原生 `Focus` 后代也会计入 `focusWithin`，中间的 `FocusScope` 和 `ExcludeFocus` 仍然生效。

```dart
Div(
  style: Style(onFocus: Style(bgColor: Color(0xffffffff))),
  event: Event(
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

`Semantics` 声明标签、角色、状态和动作。静态声明可以直接放在 `const Div` 中，例如 `const Div(semantics: Semantics(label: '提交', button: true), child: '提交')`。便利参数与完整的 `properties` 互斥，后者也支持常量。动态状态和闭包按普通构造传入即可。

`const Semantics(container: true, explicitChildNodes: true)` 可建立保留后代节点的区域容器。

模态内容用 `Semantics(blockPreviousSemantics: blocked)` 动态屏蔽同一边界内先绘制的兄弟语义。关闭时也显式传入 `false`，使阻断宿主与内容边界保持稳定，切换不会重挂子组件；普通语义声明沿用原有渲染结构。


# Div 性能架构分析报告

> **文档定位：** 现状审计，仅记录已存在的设计、优化及其适用边界。后续改进方案单独见《Div 性能优化方案》。

## 1. 执行摘要

Div 并不是将多个 Flutter Widget 简单包装成一个便捷组件，而是一套直接建立在 Flutter Rendering 层上的、具有声明式样式解析和增量更新能力的渲染基础设施。

核心设计是把布局、绘制、交互状态、样式级联、继承和动画分别实现为内部模块，再由 `RenderDiv` 协调，而不是要求每项视觉属性都对应独立的 Widget 或 RenderObject。

**静态审计结论：** Div 已经形成完整的性能优化体系。最关键的成果是低复杂度场景有快速路径、未启用功能按需分配、状态变化按实际声明触发级联、动画直接提交渲染层，以及变化字段按影响范围选择失效通道。

这些机制能够解释为什么一个功能丰富的通用 Div，在纯色矩形场景仍可能具有接近 `SizedBox + ColoredBox` 的执行成本。

### 1.1 审计范围与规模

| 项目 | 核对结果 |
| --- | ---: |
| `view.rar` 内 Dart 文件 | 65 |
| Dart 源码物理行数（含空行和注释） | 16,877 |
| `Style` 构造参数 | 73 |
| `TransitionField` 枚举成员 | 53 |
| 字段位图容量 | 60 |
| `BenchmarkProbe` 计数字段 | 26 |

行数以文本拆行统计；路径均以压缩包内的 `view/` 目录为根。探针数量已重新核对，修正先前分析中的 24 项说法。枚举成员数不代表所有字段都可连续插值，其中包含离散字段。

### 1.2 优化概览

| 模块 | 已实现的关键优化 | 主要减少的成本 |
| --- | --- | --- |
| 样式声明 | 稀疏编译、身份缓存、变体预扫描 | 重复字段扫描与规则解析 |
| 级联 | 状态位图门控、字段组引用快路径 | 无效状态解析、重复差异检测 |
| 继承 | 结构共享、显式声明截断、变量按键订阅 | 对象复制、后代更新与 rebuild |
| 动画 | 活跃字段集合、共享 transition 时钟、批量提交 | 多时钟管理、完整样式重算、Widget 更新 |
| 布局 | 字段级失效、无界尺寸才查找参照 | 无必要的布局与祖先遍历 |
| 绘制 | OP 位图、纯色快速路径、零装饰直通 | 无效几何、绘制资源、图层包装 |
| 内存 | 多模块延迟实例化、对象复用 | 未使用功能的常驻开销 |
| 事件与焦点 | 按需分发、活动分支剪枝、共享全局监听 | 每节点监听与无关事件遍历 |
| 文本 | 内置文本引擎、配置键缓存、选区缓存 | Widget 管理、重复排版及资源分配 |
| 可观测性 | 26 项断言型探针 | 优化回归的定位成本 |

## 2. 总体架构

```mermaid
flowchart TD
    A[Div / DivElement] --> B[绑定父级与环境]
    B --> F
    C[Style 声明] --> E[StyleEngin.evaluate]
    D[StyleSpec 稀疏字段] --> E
    T[EventEngin 可选] -->|按压| F
    F[交互、主题、断点、继承] --> E
    E --> G[目标样式 target]
    G -->|有动画| H[关键帧与过渡采样]
    G -->|无动画| I[RenderDiv._commitResolved]
    H --> I
    N[手工 ResolvedStyle] -->|applyStyle| I
    I --> J[DamageRouter]
    J --> K[Layout / Paint / Semantics]
    J --> L[InheritedDelta → SubtreeWalker]
```

以上为职责关系示意，不等同于严格调用顺序或完整 Widget 树。`div.dart` 定义 `Div extends RenderObjectWidget`，`element/element.dart` 定义 `DivElement extends RenderObjectElement`，`render/div.dart` 定义 `RenderDiv extends RenderBox`。不同内容形态仍可能产生子 Widget、子 RenderObject 或语义辅助节点，并非所有 Div 用法都只有一个运行时节点。

架构上明确区分四种工作频率：声明创建或变更、环境/状态级联、动画逐帧采样、实际布局和绘制。将这些阶段解耦，是避免高级 API 在每一帧付出完整计算成本的基础。

## 3. 样式声明与级联优化

**从哪里断点？** 独立计算直接看 [StyleEngin.evaluate](style/engin/engin.dart)。普通 Div 首挂看 [`_attachStyle`](render/binding.dart) → [`_reresolve`](render/timeline.dart) → 同一个 `evaluate`。只画结果时从 [`applyStyle`](render/div.dart) 开始，前面三步都不走。

### 3.1 稀疏样式编译与身份缓存

[StyleEngin.evaluate](style/engin/engin.dart) 决定要不要建表。[StyleSpec._read](style/engin/spec.dart) 只把非空属性交给写入方。默认继承下首次解析 `Style(width: 48, height: 8)`，两项直接写进结果，不预建列表。需要逐字段覆盖、入场过渡或关键帧时，`declarations` 才将非空项保存为 `(TransitionField, Object)` 列表。继承剪枝或动画需要显式声明位图时再从列表推导一次。

`Expando<StyleSpec>` 按声明对象身份缓存，使用同一个 `const Style` 的节点可以共享。默认继承输入下的纯静态声明，[还可以复用整份结果](style/engin/README.md#什么时候能复用整份结果)。缓存不持有宿主。

**边界：** 首次遇到新身份样式仍要检查属性；值相等但身份不同的动态声明不会自动共享这份缓存。已解析字段组也不等同于稀疏声明本身，不能据此认定所有级联与差异比较都只扫描非空字段。

### 3.2 变体预扫描与状态门控

`StyleVariants._scan()` 缓存嵌套变体、触发条件位图、过渡/动画声明存在性以及变体变量信息。状态变体按规则优先级和嵌套具体程度应用。

`activeVariantsOf()` 在当前状态与变体状态位无交集时直接退出。[组合输入](render/binding.dart)和 [StyleEngin 实例](style/engin/engin.dart) 通过 `StyleVariants.matchesDiffer` 判断命中的分支是否真的改变。只有 `onSelected.onHover` 时，未选中先悬停不触发求值，之后选中才应用这条规则。

因此，不声明 Hover 样式的节点并不会仅因为 Hover 状态变化就必然执行完整 cascade；没有动画、主题或断点相关声明的节点也不必承担相应的全部订阅工作。

### 3.3 字段分组与跨平台位图

`FieldMask` 使用两个 30 位整数表示 60 个字段，考虑了 dart2js/DDC 的位运算限制，避免依赖 JavaScript 不安全的大整数位操作。位运算辅助方法具备内联提示。

`CascadeTick.tick()` 通过引用判断 `textStyle`、`inheritedBox` 和 `box` 是否变化。文字组还要比较对齐及五个局部字段，避免在 `TextStyle` 未变化时漏掉段落或装饰更新。只对可能发生变化的组逐字段比较。

首次挂载时，在无动画条件下还会跳过部分本来已经由初始脏位覆盖的差异工作；需要合成更新和继承消费者的情况单独保留。

## 4. 结构共享与继承传播

**源码：** `style/engin/builder.dart`、`../../styles/style/resolved.dart`、`style/engin/inherited_vars.dart`、`style/internal/damage.dart`、`style/internal/state/vars_dependents.dart`、`render/div.dart`。

### 4.1 不可变解析快照与懒写缓冲

`ResolvedStyleBuilder.fromParent()` 直接借用父级的 `textStyle`、`textAlign`、`inheritedBox` 和 `inheritedVars`，不复制局部字段。动画使用 `fromExisting()` 保留上一份快照的全部值，只更新本帧写入的字段。

文字、继承盒和本地盒的缓冲区只在各组首次写入时创建，初值来自对应快照。写入 `null` 即清空，未写入或结果相同的组复用原引用。

### 4.2 按字段截断继承传播

[DamageRouter.route](style/internal/damage.dart) 在一次提交中收齐可继承字段、变量变化和主题动画掩码。它把这次提交的元组交给 [SubtreeWalker.walkWithState](style/internal/inheritance/subtree_walker.dart)，同一条继承边只访问一次。

子级 `reresolveFromInheritance()` **先**换上最新父快照，**再**剔除本地显式覆盖的字段。例如父红 → 蓝而子显式为绿，子无需为这次颜色更新重排，日后移除绿仍能恢复蓝。变量和未被遮挡的字段一起变化时最多完整求值一次。下一层只接收该子级实际提交的差异；回调产生的新提交和其他根互不屏蔽。

### 4.3 变量依赖按实际键追踪

`VarsBuildDependents` 只为实际读取的键登记依赖。单读者、单键直接保存引用；多读者使用宿主局部的 [键 → 读者索引](style/internal/state/var_index.dart)。[每个桶](style/internal/state/var_bucket.dart) 随成员数量和槽号跨度在单槽、短数组、稀疏块与连续位图之间切换。同一次提交只比较活跃键，多个变化键共同命中同一读者也只请求一次 build。

变量源实际通知前才清掉该读者在本源的读取记录，下一次构建按新分支收集。普通回调只能补读，外部原因触发的构建不主动清理旧键，停读后仍允许一次校准。跨构建域的延期通知按 Element 保存首次已见值，回到基线则不重建。离树先退订再复用槽号。见[对照基准与边界](../../../../../benchmarks/test/src/cores/div/get_var/INDEX.md)。

变量继承有独立更新路径：无变体变量时可直接合并变量表，等值时截断；存在变体变量时回退到完整级联，以保留覆盖语义。变量表自身也已有引用稳定化机制。

## 5. 动画运行时

**源码：** [`_onAnimTick` 与 `_commitSample`](render/timeline.dart)、[字段采样](style/internal/cascade/tick.dart)、[提交](render/div.dart)、[过渡驱动](style/internal/animation/driver.dart)、[帧时钟](style/internal/animation/frame_clock.dart)、[关键帧](style/internal/animation/keyframe_runner.dart)。

### 5.1 target / committed 双快照

目标样式表示当前状态最终应该达到的值，提交样式表示这一帧实际消费的值。状态切换时计算目标；动画期间修改提交值，避免每帧从完整声明重新解析。

当正在运行的动画目标值没有改变时保留现有时间线；祖先主题动画采样不会在每个子节点被重新套上一轮本地过渡。零时长且零延迟的普通 transition 直接应用目标值。

### 5.2 活跃字段共享时钟

- 仅在存在过渡需求且满足门控条件时创建 transition driver。
- 首次真正播放才创建 `Ticker`，结束后停止并保留时钟供后续复用。
- 单节点的多个 transition 字段共享一个时钟，并通过活跃字段 Map 管理。
- 活跃字段列表快照仅在集合成员变化时重建；完成列表按需分配。
- 关键帧 Runner 使用独立动画管理通道，不应误解为一个全局 Ticker 驱动全部动画。
- 支持 `TickerMode` 的 enabled / forceFrames 环境更新。

### 5.3 动画字段批量提交

`CascadeTick.writeFieldsFromAnimation()` 逐一检查采样值是否实际变化，仅在第一个变化出现时创建 Builder：

```dart
if (_valuesEqual(old, entry.value)) continue;
builder ??= ResolvedStyleBuilder.fromExisting(oldCommitted);
spec.write(builder, entry.value);
changed = FieldMask.setBit(changed, entry.key.index);
```

全部采样值相等时直接返回旧快照；多个字段的变化合并为一次构建和提交，不再为每个字段分别复制完整样式。

**关键结论：** `_onAnimTick()` 直接调用字段批量更新并提交 `RenderDiv` 的解析样式，Widget build 不是 Div 自身字段动画的必经路径。显式订阅文字样式或变量的外部 Widget 仍可能需要 rebuild；真实继承消费者也可能产生额外更新。

## 6. 精细失效与布局优化

**源码：** `style/internal/damage.dart`、`style/engin/field_spec.dart`、`render/div.dart`、`render/layout_reference.dart`、`render/_intrinsics.dart`。

`DamageRouter.route()` 根据变化字段位图选择失效路径，空变化直接返回：

```dart
if (changedMask.isEmpty) return;
if (FieldMask.and(changedMask, layoutAffectingMask).isNotEmpty) {
  host.markNeedsLayout();
}
if (FieldMask.and(changedMask, paintAffectingMask).isNotEmpty) {
  host.markNeedsPaint();
}
```

| 字段类别 | 更新特征 |
| --- | --- |
| 背景色、边框、轮廓 | 主要为 Paint；边框与轮廓不占内容布局空间 |
| 宽高、约束、内外边距 | 影响 Layout |
| 字号等排版属性 | 影响文本排版及布局 |
| Transform、ClipPath | 绘制更新，同时维护命中边界和语义几何 |
| Opacity、Filter / BackdropFilter | 根据实际条件更新绘制和合成状态 |
| Cursor | 无像素变化时仍可请求视觉更新以刷新鼠标光标 |
| 可继承字段 | 通过继承位图向必要后代传播 |

注意：文字颜色属于视觉更新，不代表内部 `TextPainter` 完全没有重新配置或排版调用；Paint-only 也不保证 GPU 成本低。

布局侧具有有界约束快速路径，百分比尺寸只有在当前轴无界时才查询祖先参照，避免每次布局都向上遍历。固有尺寸接入 RenderBox API，旧手工 intrinsic cache 的分配探针已保留但恒为零。

## 7. 绘制快速路径与资源复用

**源码：** `render/paint_controller.dart`、`render/div.dart`、`render/box_painter.dart`、`../../styles/style/style.dart`。

### 7.1 OP 位图与零装饰直通

`_PaintController.classifyPaintOps()` 将最终盒装饰转换为背景、圆角、边框、阴影、渐变、滤镜等绘制 OP 位。解析 Box 引用不变时复用分类结果。`RenderDiv.paint()` 对无装饰和纯矩形底色保存 `_directPaintFor`。这两种形态直接画底色（若有）和内容，无需创建 `_PaintController`。已有控制器在换装时仍负责清理图片和图层。

### 7.2 纯色矩形快速路径

```dart
if (bits == _opBg) {
  context.canvas.drawRect(
    outerRect,
    _solidColorPaint..color = box.bgColor!,
  );
  _host.paintContent(context, offset);
  return;
}
```

仅存在纯背景时，不建立通用圆角几何、Path 或 Shader，直接通过共享 Paint 绘制矩形。没有包裹层需求时，复杂装饰也可以直接按 OP 发射，避免无必要的包裹闭包和图层。

这是用户所描述的纯矩形成本接近 `SizedBox + ColoredBox` 的直接源码依据；整体挂载、内存和布局成本是否接近仍需测试。

### 7.3 图层及绘制资源生命周期

半透明节点根据合成需求复用 OpacityLayer，避免重复包装；背景图片 Painter 与滤镜 LayerHandle 跨帧保留，移除对应 OP 后释放相关资源。

`Border` 对统一边框保存原始值并懒派生单边对象；实线统一边框可以一笔绘制。预设裁剪形状通过 `Expando<Path>` 缓存单位路径，再按尺寸变换并返回新 Path。恒等滤镜可返回空过滤结果，多个颜色滤镜可合并为一个矩阵。

复杂几何、Shader、阴影及滤镜实际使用时仍有真实绘制成本；OP 分类缓存并不等同于已经缓存所有绘制资源或路径。

## 8. 按需分配、交互与焦点

**源码：** `render/div.dart`、`focus/binding.dart`、`../../foundation/focus/indicator.dart`、`event/engin.dart`、`event/pointer/route.dart`、`render/hit_bounds.dart`。

| 对象或资源 | 分配或登记时机 |
| --- | --- |
| `_PaintController` | 复杂装饰或物理像素换算；普通纯色矩形不需要 |
| TextEngine / 文本协作体 | 需要内部文本或图标等内容处理 |
| EventEngin | 存在相应事件或状态需求 |
| StyleAnimationDriver | 通过过渡需求门控 |
| Ticker | 首次开始播放 |
| KeyframeRunner | 存在关键帧动画声明 |
| 焦点、状态源、变量订阅对象 | 有对应能力或消费者 |
| 按压、连击、键盘、拖拽、缩放与速度缓冲 | 对应交互被声明或实际发生 |
| 背景及滤镜 LayerHandle | 相关绘制路径真正使用 |

纯 Hover 样式可以借助 MouseTracker 更新，不必为这一个状态建立完整 EventEngin。事件回调更新与视觉失效解耦；禁用子树时通过活动输入登记识别需要结清的分支。

焦点轮廓管理使用全局监听入口与 Flutter View ID 分桶，只有存在需要撤销焦点环的登记者时才挂载监听。最后一个登记者退出时清理监听，避免每节点独立注册全局回调。

溢出命中边界采用缓存、延迟失效和剪枝，并复用部分变换计算。这样即使统一 RenderObject 支持大量交互能力，简单节点也不必全部初始化。

## 9. 文本与内容优化

**源码：** `text/engine.dart`、`text/painter.dart`、`text/selection.dart`、`element/element.dart`、`element/content_binding.dart`。

Div 支持字符串、图标及富文本等内容载荷，能够在内部引擎完成相应的排版与绘制，而不必为纯文本一律构建 Text / RichText Widget 链。

已实现的机制包括：

- 文本载荷等值判断，避免无效内容更新。
- TextPainter 配置键比较，配置不变时跳过重复设置。
- 测量 Painter 复用，并尽可能共享配置。
- 选区换色覆盖层缓存，避免同一帧中每个选区矩形分别创建和布局 Painter。
- 排版与绘制字段失效分类，减少无效外层布局。
- `ValueListenable` 内容更新尝试直接更新渲染载荷；支持的载荷变化可绕过 Widget rebuild，不支持的形态仍需正常协调子树。

例如 `element/element.dart` 的直接更新入口使用：

```dart
renderDiv.content?.tryUpdatePayload(value) ?? false
```

这一设计对于实时状态文字、计数器、桌面列表具有潜在优势，但文字变化仍可能需要重新排版与绘制，不能解释为无成本更新。

## 10. 性能观测能力

**源码：** [BenchmarkProbe](../../foundation/benchmark_probe.dart)。

计数覆盖样式求值、结果构建、布局、继承、各类按需实例化、焦点监听、事件路径及文本排版。核心探针的增量调用采用断言路径，适合在启用断言的测试环境中检查结构性不变量。

代表性指标：

| 指标 | 用途 |
| --- | --- |
| `cascadeTickCount` | 进入目标求值的次数，含命中缓存 |
| `declarationListCount` | 真正分配字段表的次数，直接读静态计数，不在 `snapshot()` 中 |
| `builderBuildCount` | 统计解析快照构建次数 |
| `performLayoutCount` | 统计 RenderDiv 布局次数 |
| `propagateCount` | 统计继承传播入口次数 |
| `animDriverInstantiateCount` | 检查动画驱动器懒分配 |
| `paintControllerInstantiateCount` | 检查无装饰快速路径 |
| `eventDispatcherInstantiateCount` | 检查事件分发器按需创建 |
| `focusStateInstantiateCount` | 检查焦点对象按需创建 |
| `eventTerminateVisitCount` | 检查事件结清访问范围 |
| `textPainterConfigureCount` | 检查主 TextPainter 实际配置次数 |
| `selectionOverlayLayoutCount` | 检查选区覆盖层排版次数 |
| `forgottenChildrenAllocCount` | 检查富文本多子路径的集合分配 |

断言型计数用于正确性和结构性回归测试，不能直接用于断言被关闭的 Profile/Release 性能数据。源码中还存在独立于 BenchmarkProbe 的调试计数，不能将“核心探针可裁掉”扩大解释为所有调试统计都必然零开销。
