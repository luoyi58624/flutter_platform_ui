# 文本内核

`TextEngine` 是 `RenderDiv` 内部负责文字的普通对象，本身不是 `RenderObject`。`StyleEngin` 求出样式，`RenderDiv` 给出盒内约束，`TextEngine` 通过[本包的 `TextPainter`](painter.dart#L14) 调用 Flutter 排版和绘制。

[本包的 `Text`](../../text.dart#L14) 继承 `Div`，传入字符串也走下面这条路。如果把 Flutter 自带的 `Text` 作为 `Div.child` 传入，外层 `Div` 挂载的是 Widget 子树，段落由 Flutter 的 `RenderParagraph` 负责。

## 从 `Div(child: 'Ag')` 开始读

| 断点 | 这一步要看什么 |
| --- | --- |
| 1. [`_rebuildChildrenAndPayload`](../element/content.dart#L52) → [`commitContent`](../render/frame.dart#L10) → [`DivContent.create`](../render/content.dart#L28) | 普通 Widget 作为子树挂载；矢量图标走 `IconEngine`；字符串进入 [`TextEngine.create`](engine.dart#L117)。 |
| 2. [`_updateEnvironment`](binding.dart#L123) | 组件用一个独立 Element 登记文字方向、区域、缩放与无障碍依赖，换成非文字内容时可以撤销。它不创建新的渲染盒。 |
| 3. [`RenderDiv.performLayout`](../render/render.dart#L424) → [`TextEngine.layout`](engine.dart#L779) → [`layoutContent`](engine.dart#L508) | 盒子给约束，文字模块[配置排版器](engine.dart#L424)、测量文字并返回所需大小。盒子定好大小后，[`finishLayout`](engine.dart#L793) 再确定对齐偏移。 |
| 4. [`TextEngine.paint`](engine.dart#L833) → [`paintContent`](engine.dart#L598) | 普通字符串复用布局输入，配置没有失效就直接画已有段落；选区、裁剪、渐隐、行内组件各有条件。 |

第二遍再看两类更新：[`setPayload`](engine.dart#L288) 处理换字，[`styleCommit`](engine.dart#L898) 区分需要重新排版和只需更新绘制的样式变化。只想理解第一次显示文字，可以先跳过混排、指针命中和选区。

## 文件分工

| 文件 | 职责 |
| --- | --- |
| [engine.dart](engine.dart) | 内容载荷、环境与样式、排版测量、子项布局、命中、语义及绘制顺序 |
| [inline.dart](inline.dart) | 组件提供行内片段的内部协议、自行处理缩放的组件占位 |
| [icon_span.dart](icon_span.dart) | 字体图标的字形、样式继承与复制偏移 |
| [resolver.dart](resolver.dart) | 可选的显示策略、结果订阅、帧前合并和运行时切换 |
| [selection.dart](selection.dart) | 文档选区参与者、范围与边界查询、文本快照、端点几何、选中绘制和缓存 |
| [binding.dart](binding.dart) | 作为 DivElement 的 part 管理可撤销的文本环境依赖和行内 Widget 插槽 |
| [painter.dart](painter.dart) | 公开的 `TextPainter`：全局字重策略、选中字色覆盖层与测量副本 |
| [style_adapter.dart](style_adapter.dart) | Span 样式合并及与编辑器共用的选中覆盖层样式 |

## 普通字符串

无外部解析器时，`TextEngine.create` 直接保存原文和显示值。常规排版只生成最终的 `TextSpan`；
读取 `structure` 或查询命中片段时才补建原始树。`widgetSpans` 不触发补建。没有行内组件时，
真实布局既不提交占位尺寸，也不向段落请求占位矩形。换成混排或启用无障碍覆盖仍按原规则处理。

## 行内组件

混排时，`TextContent` 通过内部协议 `InlineSpanProvider` 获取片段，不导入具体组件或加载器。
`Icon` 将普通字体图标转换为 `FontIconSpan`；需要保留节点时返回 `SelfScaledWidgetSpan`，
字体图标按基线对齐，矢量图标和空占位按中线对齐。显式传入的普通 `WidgetSpan` 仍按段落字号缩放。

混排中的 Flutter `IconData` 由内核处理：普通字形写入段落，需要方向镜像的字形用独立
`Div` 按阅读方向绘制。单个 `Div(child: widget)` 不经过混排协议，仍原样挂载组件。

## TextResolver

安装一次，全局生效。现有 `Div(child: 'Submit')` 和 `Text('Submit')` 不必改写。

```dart
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart';

final class Dictionary implements TextResolver {
  final submit = ValueNotifier('Submit');

  @override
  ValueListenable<String>? resolve(String source) => source == 'Submit' ? submit : null;
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final dictionary = Dictionary();
  TextResolver.instance = dictionary;
  runApp(const Directionality(textDirection: TextDirection.ltr, child: Div(child: 'Submit')));
  // 也可以在异步任务完成后更新同一个结果源。
  dictionary.submit.value = '提交';
}
```

- **声明与显示分开。** `resolve` 仅接收源字符串，返回 null 表示跳过，空串是合法的显示值。相同源可以共享结果。
  同一帧的多次通知只提交末值，不改业务数据、不重建 Widget；排版、选择、复制、命中和默认语义使用显示值，
  显式朗读名不改写。换行或截断仍由原组件的约束决定。
- **范围。** 支持非空字符串和普通无子项、无识别器、无进入/退出回调、无独立语义标签或逐字朗读的
  `TextSpan`。图标、数字、任意对象、混排、`Text.rich`、原生 Flutter 文本和编辑器正文直接跳过。
  行内独立的 Div 仍按自身声明判断。
- **生命周期。** 插件同步返回缓存或占位结果，不在解析中阻塞、改全局策略或通知其他节点。
  应用切换语言时替换实例，关闭时赋 `TextResolver.instance = null`。切换会在帧前遍历标准渲染根；
  自建离屏树重挂时再校准。插件拥有监听源，要等最后一名监听者离开再释放，并防止旧请求写回新结果。
- **选区。** 显示值整串替换时，落在该文本内的选区端点分别回到 0，跨越的中间段保持选中；
  全选覆盖完整新内容。离屏快照和拖选见[文档选择](../../selection/README.md)。
- **隐私。** 作用域是整个 isolate，不限可见区域，也无法仅凭字符串判断来源。引擎不联网；
  使用远程插件前应明确授权、限制允许发送的内容。参见[离线和 Google 翻译示例](../../../../../../../../element_plus/examples/translation_example/README.md)。

## TextPainter

文本引擎、编辑器行与占位文字共用 `TextPainter`，它在 `TextPainter` 之上补充三项能力：

- `fontWeightResolver`：每次 `setText` 按根样式的数字字重查询 Android 系统映射。缺档时保留原文，原文显式指定的 `wght` 通过样式继承覆盖默认值。可直接替换回调、赋 `null` 关闭，或赋回 `TextPainter.defaultFontWeightResolver` 恢复。策略变化后需重新提交原始文本。
- `selectionOverlay` / `paintWithSelection`：选中字色覆盖层复制全部段落参数、占位尺寸和
  上次排版约束，只替换前景色并清除文字背景。文本、段落参数、占位尺寸或约束变化时自动作废，
  字色不变则复用。绘制顺序为选区外正文、选区背景、选区内覆盖层。
- `measurer` / `syncMeasurer`：常驻测量副本，供 dry layout、固有尺寸与空格宽度探测复用，
  不改动正式排版；参数未变时沿用副本上次的排版缓存，主排版失效时同步作废副本，包含字体延迟加载。

`selection.dart` 是 `engine.dart` 的手写 `part`，其私有适配对象持有
选择参与者、行带与选区矩形缓存。内容查询读取所属引擎的
显示文本和当前排版结果。普通文字首挂、排版和绘制不创建适配对象。
进入可选文档时才创建并登记参与者；显式查询选区几何也可单独创建适配对象，不会自动登记参与者。

`TextEngine` 保留原有选择查询接口并委托给适配对象。原文、样式或布局变化时，
由引擎通知适配对象清理缓存；引擎释放时一并释放参与者与排版器，覆盖层和测量副本随排版器释放。
组件在同一份样式和已登记的文字环境下，绘制复用布局输入；手工盒子没有环境订阅，仍从当前 View 读取。
`_matchesPainter` 对照上次使用的排版输入，同时检查可能独立变化的合成透明度和全局字重策略。
排版配置未变时，dry layout 与固有尺寸直接复制正式排版器已解析的文本，不会替换主排版器的输入。

`RenderDiv.performLayout`、主 `TextPainter.layout` 和底层段落重建是三件事。仅换颜色时，
Flutter 保留排版几何，绘制阶段不再主动调用主排版器的 `layout`；底层仍可能重建段落。
字号、字体变更、行宽基准变化等导致几何失效时才需要重排。参见[真实排版计数测试](../../../../../test/src/cores/div/text/painter_test.dart)。

绘制时，引擎管理溢出裁剪、渐隐与真实行内 Widget；适配对象在该裁剪范围内
通过 `paintWithSelection` 绘制文本、选区背景和选中覆盖层。
选择手势、自动滚动、句柄和菜单仍由 [选区模块](../../selection/README.md) 的公共运行时负责。

选区背景使用直角色带，背景色与选中文字色读取继承后的 `Style.onSelection`。

选中的真实换行与跨成员的段落换行补一个正文空格宽的色块，空行也保留窄标记。
段落换行由文档发布独立绘制标记，范围相同而该标记变化时仍重绘并更新矩形缓存。
标记不改变文本布局、字符偏移或复制内容，与正文选区背景一起绘制。
