# 盒模型、状态与语义

## 宽高和约束

从外到内依次看 `margin`、视觉盒、`padding` 和内容区。`width`、`height` 描述盒子自身，父约束仍然有效。`alignment` 管理内容在可用空间中的摆放。边框和轮廓的内外位置由 `BorderAlign` 决定，不额外挤占内容空间。

```dart
Div(
  style: const Style(
    width: '100%',
    maxWidth: 480,
    height: 112,
    padding: EdgeInsets.all(16),
    alignment: Alignment.centerLeft,
    bgColor: Color(0xffe8f5f1),
  ),
  child: const Div(child: '内容可以比盒子窄'),
);
```

**子节点默认只收到最大尺寸限制，不会被强制撑满。** 例如没有自然尺寸的 `CustomPaint`，应给出 `size`，或在有界内容区中使用 `SizedBox.expand(child: CustomPaint(...))`。

- 数值按逻辑像素解释。`'80%'` 或 `Dimension.percent(80)` 表示参考尺寸的 80%，不是 0.8%。百分比在无穷参考尺寸下不能解析。
- `Style.resolveLength(value, available)` 方便直接换算；`Dimension.parse` 可以解析数字、数字字符串、百分比和现有 `Dimension`。`auto` 或无效值不产生固定尺寸，不能把 CSS 的 `calc(...)` 字符串直接当表达式执行。
- `widthFactor`、`heightFactor`、最小/最大尺寸、`aspectRatio` 等见 [Style](./style#style)。`RenderDiv.boxSize` 不含外边距，内容区从 `contentOrigin` 开始。不要把视觉盒、内容区和语义边界当成同一个矩形。

## 文字与绘制

字体、字色等可继承，`textAlign` 单独继承。`softWrap`、`maxLines`、`textOverflow`、`textDecorationLine` 和 `textBackgroundColor` 只作用于当前节点。要在某段文字上省略，设置在实际承载它的 `Div` 上，并提供有限宽度。

```dart
const Div(
  style: Style(
    maxWidth: 220,
    maxLines: 1,
    textOverflow: TextOverflow.ellipsis,
    textOptions: TextOptions(locale: Locale('zh', 'CN')),
    options: StyleOptions(pixelSnap: true, physicalPixels: true),
    border: Border.all(borderWidth: 1, borderColor: Color(0xff95aca6)),
  ),
  child: '这是一段受宽度和行数限制的说明文字',
);
```

`options` 和 `textOptions` 只在基础样式中声明，不向后代继承，不放进状态、断点、入场或关键帧。`pixelSnap` 在绘制时对齐盒子边缘，不重排文字；`physicalPixels` 把描边、轮廓及阴影的部分参数按物理像素解释。二者独立且默认关闭，已经手工除过设备像素比时不要再开启物理单位。预留字段在 [StyleOptions](./style#styleoptions) 中单独标明。

颜色、背景图片、渐变可分层绘制。`BoxShadow(inset: true)` 绘制内阴影；`outline` 适合焦点轮廓；`clipPath` 自定义外形。`filter` 作用于内容，`backdropFilter` 处理背后画面。见[绘制类型](./paint)。

## 状态与变量

在当前 `Div` 的后代中调用 `Div.of(context)`，没有把握时使用可空的 `Div.maybeOf(context)`。仅获取 `StyleContext` 不会订阅所有状态，实际读取时才记录依赖。用创建外层 `Div` 之前的 context 会读到更外面的祖先。

| 读取值 | 含义 |
| --- | --- |
| `hasHover`、`hasTap` | 指针悬停、当前按压反馈 |
| `hasFocus`、`hasFocusWithin`、`hasFocusVisible` | 自身主焦点、含子树的焦点、是否显示焦点指示 |
| `isSelected`、`isDisabled`、`isDark` | 受控状态与当前明暗 |
| `textStyle`、`selectionStyle` | 当前文字和选区样式 |
| `getVar<T>(key)` | 按键读取并订阅继承变量；缺失返回 `null` |

`Style.vars` 的键可以是字符串、枚举或类型。子层可覆盖同名键；同类型且支持模型合并的值逐字段合并。按 `double` 读取时允许 `int`，其他类型不匹配会抛出 `TypeError`。更新集合值时换用新实例，不要在原集合上修改后期待依赖刷新。

同层的选中样式可以覆盖焦点样式，暗色和禁用样式还能覆盖选中样式。复杂组合直接嵌套，例如 `onSelected: Style(onHover: Style(...))`，而不是自行维护一组重复的布尔变量。

## 主题和断点

```dart
ThemeModeProvider(
  data: const ThemeModeData(brightness: Brightness.dark, duration: Duration(milliseconds: 200)),
  child: BreakpointProvider.container(
    child: Div(
      style: const Style(
        padding: EdgeInsets.all(24),
        sm: Style(padding: EdgeInsets.all(8)),
        onDark: Style(bgColor: Color(0xff142c29), color: Color(0xffe5f7f1)),
      ),
      child: Builder(builder: (context) => Div(child: context.sm ? '紧凑' : '常规')),
    ),
  ),
);
```

`ThemeModeData` 中的明暗、时长和曲线逐项继承；根默认跟随平台明暗、零时长、线性曲线。`ThemeModeProvider.maybeOf` 读取并订阅补齐后的配置；`switchingOf` 仅读取明暗切换当帧，不建立依赖。切换当帧使用主题的统一过渡，平常的交互沿用局部过渡。

`xs / sm / md / lg / xl` 默认分别判断宽度是否 **≤ 320 / 640 / 1024 / 1920 / 2560**，不是互斥区间。宽度 600 同时命中 sm、md、lg、xl。`context.isMobile` 对应 sm，`isDesktop` 是其反面，不代表操作系统。

- `BreakpointProvider` 沿用上层宽度基准，根作用域按窗口宽度。新 `BreakpointData` 替换整组上界，不逐字段合并。
- `BreakpointProvider.container` 以自身约束的最大宽度为准，要求有限宽度，不放进需要固有尺寸或 dry layout 的父级。
- 只关心一档时读 `context.sm`；需要多档用 `BreakpointProvider.matchOf(context, mask)`。常量和读取入口见[环境 API](./environment)。

## 过渡和关键帧 {#motion}

```dart
Div(
  style: Style(
    width: expanded ? 240 : 120,
    height: 48,
    bgColor: const Color(0xff117467),
    starting: const Style(opacity: 0),
    transition: const [
      Transition.fields({TransitionField.width, TransitionField.opacity}, Duration(milliseconds: 200)),
    ],
  ),
);
```

`starting` 是入场起点，`transition` 决定哪些字段在变化时插值。单字段用 `Transition.field`，多个字段用 `Transition.fields` 和集合，需要全覆盖再用 `Transition.all`。可选字段见 [TransitionField](./motion#transitionfield)。

需要中间帧或重复播放时，用 `animation` 列表。`Animation.keyframes` 以 0 到 100 的**整数百分比**为键。关键帧相同而仅调整时间参数时，沿用原动画时钟；换关键帧才重新开始。

```dart
const Style(
  animation: [
    Animation(
      keyframes: {0: Style(opacity: 0), 60: Style(opacity: 1), 100: Style(opacity: 0.8)},
      animationDuration: Duration(milliseconds: 600),
      animationFillMode: .forwards,
    ),
  ],
);
```

## 焦点和语义 {#semantics}

`autofocus`、焦点样式或键盘激活可以按需建立焦点节点。仅监听冒泡的按键不添加 Tab 落点。工具条点击时需要保留输入框焦点，可用 `KeepFocusScope`，或在单次按下时调用 `e.preserveFocus()`。键盘策略见[激活键](../event/input#keyboard)。

辅助技术不能仅凭颜色推断业务状态。让指针、键盘和语义动作复用同一个业务函数：

```dart
Div(
  selected: pinned,
  event: Event(config: const EventConfig(keyboardActivation: .button), onTap: (_) => togglePin()),
  semantics: Semantics(label: '置顶', button: true, toggled: pinned, onTap: togglePin),
  child: pinned ? '取消置顶' : '置顶',
);
```

`Semantics` 的完整 `properties` 和以下便利参数只能选一套；语义树边界参数可以另配。

| 参数 | 用途 |
| --- | --- |
| `label`、`hint`、`value`、`textDirection` | 名称、操作提示、当前值和朗读方向 |
| `role`、`button`、`link`、`linkUrl`、`image`、`header` | 角色、按钮、链接与目标、图像和标题 |
| `enabled`、`selected`、`checked`、`toggled`、`expanded` | 可用、选中、勾选、开关和展开状态；按实际交互选择 |
| `onTap`、`onLongPress` | 辅助技术发起的动作，类型为无参回调 |
| `container`、`explicitChildNodes`、`mergeDescendants`、`exclude` | 独立边界、显式子节点、合并后代或排除子树 |
| `blockUserActions`、`blockPreviousSemantics` | 屏蔽子树指针相关语义操作，或阻挡此前绘制的兄弟语义 |
| `indexInParent`、`localeForSubtree` | 子节点顺序、子树语言环境 |

`SemanticsExt.copyWith` 和非空 `merge` 只处理树边界策略，不能用来保留并修改已有标签和动作。完整签名见 [Semantics](./environment#semantics)。

## 何时进入渲染层

Widget 在构建时读 `Div.of` 即可。自绘宿主要观察当前绘制的边框、图标或交互状态，使用 [DivRenderObserver](./render#divrenderobserver)，添加监听后配对移除。将渲染阶段的一个值同步回 Widget 用 `DivStyleBinding`，不要在布局回调中直接重建。`RenderDiv.committedResolvedStyle` 是已提交快照，动画中可能与目标值不同。

全局替换普通字符串或简单叶子 `TextSpan` 的显示结果可实现 `TextResolver`，在 binding 初始化后安装到 `TextResolver.instance`。`resolve` 同步返回 `ValueListenable<String>?`，返回 `null` 跳过；异步结果可以先显示原文再通知。它会影响布局、复制、选择及默认语义，作用范围是整个 isolate，不应直接把应用里的全部文字发给远端。
