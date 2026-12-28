# RenderDiv：把一帧画出来

入口只有 [`RenderDiv.resolved`](render.dart)。参数是已经算完的 `ResolvedStyle`，不是 `Style`。手工盒子不找祖先、不管理事件、焦点、变体、订阅或动画。组件的组合入口在 [DivElement](../element/README.md)。

```dart
import 'package:core_widgets/cores.dart' show RenderDiv;
import 'package:core_widgets/style.dart' show ResolvedStyle;
import 'package:flutter/rendering.dart';

void main() {
  const value = ResolvedStyle(box: .new(width: .pixels(48), height: .pixels(8)));
  final bar = RenderDiv.resolved(value);
  final parent = RenderProxyBox(bar);
  bar.applyStyle(const .new(box: .new(width: .pixels(48), height: .pixels(8), bgColor: .new(0xff0066cc))));
  parent.child = null;
  bar.dispose();
  parent.dispose();
}
```

## 三个断点

1. [构造器](render.dart) 直接接收首帧，第一次布局前 `committedResolvedStyle` 已可读。手工盒可离树更新，等值帧不会要求重排。`attach` / `detach` 管理内容、裁剪订阅和绘制资源，不承担样式初始化。
2. 使用者推送 `applyStyle`，在 [FieldSpecs.diff](../style/engin/field_spec.dart) 比较字段组。组件路径由 Element 提供算好的差异，二者在 [commitFrame](frame.dart) 汇合。局部选项、合成位、光标、正文、剪裁监听和布局／绘制／语义失效都在这里处理。不把差异继续送往其他 RenderObject。
3. [`performLayout`](render.dart) 决定实际几何；`paint` 选择空盒、纯色或完整装饰。只有布局之后才读取 `boxSize`。背景色变化只重绘，纯变量变化也能更新快照但不应强制布局。

## 内容与生命周期

[DivContent](content.dart) 只管理自绘内容。空盒和单个普通子盒不需要它。`updateContent('hello')` 安装文字，`updateContent(null)` 移除；手工管理一个 RenderBox 用 `add` / `remove`，不能和自绘载荷并存。`Widget`、`WidgetSpan` 和需要拆分的语义子树交给 `Div`。可用 `isContentClipped` 判断正文是否因溢出裁切，不需要访问排版内核。

[组件路径的盒子](../element/box.dart) 是一个渲染实例，不是嵌套的代理。它把命中与挂卸通知交给节点。公开的 `applyStyle`、`updateContent` 和 `semantics` 赋值对组件盒拒绝写入；控制它应更新 Widget 声明。命中对象反查节点用 `DivElement.from`，手工盒返回 null。

## 几何与布局 {#geometry-and-layout}

| 读什么 | 含义 |
| --- | --- |
| `size` | 父级看见的占位，含 margin，受父约束限制 |
| `boxOrigin`、`boxSize` | margin 内侧的视觉盒，含 padding |
| `contentOrigin` | 文字与子盒的摆放原点；对齐偏移另外计算 |
| `resolvedPadding` | 按方向解析的声明值，即使布局把 padding 委托给后代也可读 |

- [box_insets.dart](box_insets.dart) 处理尺寸、内外边距、上下限、因子与宽高比。`_layoutSimpleLeaf` 只接收固定像素的简单空盒或者无尺寸、无盒距的自绘叶子；其余走完整路径。
- [layout_reference.dart](layout_reference.dart) 在当前轴无界时找可用的百分比参照。参照变化会使依赖的后代重新布局；这条物理几何链不是样式继承链。
- [固有尺寸](_intrinsics.dart)、[成对测量](content_sizes.dart)、dry layout 和 dry baseline 都不能消耗一次性测量或改变已发布的参照。
- [时间线](../element/timeline.dart) 可请求 `measureOnLayout`。两轴共用一次真实布局回报；需要自然终点时，另用目标约束测量同一份新内容，恢复参照，再按当前帧完成布局。渲染层不保存过渡字段或时钟。

## 绘制、命中与语义

- [ResolvedBox](../../../styles/style/resolved_box.dart) 在构造时记录两组字段是否存在。固定尺寸、矩形纯色和无装饰的文字共享一份快照时，不用为每个节点逐项排查约束修饰与绘制效果。复杂效果才创建[绘制控制器](paint_controller.dart)，移除效果时仍通过它清理资源。[盒绘制器](box_painter.dart) 计算边框、几何和变换。外层顺序为滤镜、变换、必要的透明度、路径裁剪、盒内容。
- 背景滤镜、外阴影、底色、图片、渐变、内阴影、内容、边框、轮廓依次绘制。`clipBehavior` 裁内容，圆角本身不裁后代。可直接混入字色的纯文字不额外合成；否则走图层或滤镜内的透明度路径，不能重复乘 alpha。
- [命中几何](hit_test.dart) 共用绘制变换、像素平移和裁剪。[溢出范围](hit_bounds.dart) 缓存自身和可命中后代范围的并集。透明度为零跳过命中；穿透由外层 `IgnorePointer`（手工组合时用 `RenderIgnorePointer`）截断整棵子树。手工盒子的事件由调用方接入，禁用、拖拽屏障、悬停和指针聚焦在[组件侧](../element/box.dart)。
- [语义边界](../semantics/frame.dart) 使用不含 margin 的实际盒。显式语义由渲染层映射，隐式焦点由[组件盒](../element/box.dart)补齐。排查时单独确认容器和兄弟阻断；指针命中不是语义树。

## 验证

[独立布局与绘制](../../../../../test/src/cores/div/render/resolved_test.dart) · [离树和销毁](../../../../../test/src/cores/div/render/resolved_boundary_test.dart) · [本地失效](../../../../../test/src/cores/div/render/frame_test.dart) · [输入、计算、渲染手工组合](../../../../../test/src/cores/div/render/independent_test.dart)
