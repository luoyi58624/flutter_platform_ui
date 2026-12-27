# Progress

从 `package:core_widgets/cores.dart` 导入，使用 `Progress` 或 `Progress.circle` 绘制条形、环形进度。组件只负责视觉展示，不包含点击、拖动、播放计时或值绑定。

不传 `value` 即可播放加载动画。例如，默认下拉刷新器松手后显示的圆环：

```dart
const Progress.circle(
  color: Color(0xffffffff),
  strokeWidth: 2,
  style: Style(width: 18, height: 18),
);
```

传入完成量和缓冲量可展示确定进度：

```dart
Progress(
  value: 36,
  buffer: 72,
  max: 100,
  color: primary,
  trackColor: track,
  bufferColor: buffered,
);
```

`color` 必传；`trackColor`、`bufferColor` 默认透明。配色由调用方提供，不读取主题、不按状态选色、不混合或派生颜色。移动端“播放与缓冲”示例使用相同的三层颜色，交互继续由滑块提供。

`value`、`buffer`、`max` 使用相同单位。完成量限制在 0 到总量之间，缓冲量限制在完成量到总量之间。无效总量回退到 100；空或非有限完成量显示不确定进度，无效缓冲量忽略。圆环默认边长 96，可通过 `style` 的数值宽高调整。

`contentBuilder` 可选，接收归一化的 `ProgressValue`；条形内容位于尾部，圆环内容位于中央。组件不生成默认文字或图标。条形的 `style.height` 为轨道高度，有读数时整行会增高以容纳内容。横向无界且没有显式宽度时只显示读数；嵌入 Row 希望轨道占满剩余宽度可使用 Expanded。圆环在父约束不足时缩小，空间过宽时对齐文字起始侧。

系统开启减少动画时，确定进度直接显示目标值，不确定进度停在可见的弧段或扫描段，不再按帧调度。恢复系统设置后继续播放。

条形圆角遵循 `style.borderRadius`，省略时为胶囊。`fillEndOffset` 按像素调整完成层与缓冲层的末端，结果限制在轨道内；`foregroundPainter` 接受标准 `CustomPainter`，刻度或指示点可直接绘制在同一节点上，组件仍不包含交互。

`fillGradient` 用渐变代替 `color` 填充完成层，着色范围是完成层自身的矩形，纵向渐变即可形成光泽；`fillBorder` 在条形完成层内侧描边并沿用同一圆角。两者只作用于完成层，轨道和缓冲层仍用纯色。

```dart
Progress(
  value: 40,
  color: primary,
  motion: ProgressMotion.bounce,
  fillGradient: const LinearGradient(angle: 180, colors: [light, primary]),
  fillBorder: Border.all(borderColor: dark),
  style: Style(height: 10, borderRadius: BorderRadius.circular(3)),
);
```

进度和缓冲共用一个动画时钟，`duration` 默认 200ms，传 `Duration.zero` 可立即更新并停止已有过渡，供滑块等跟手场景使用。条形高度可通过 `style.height` 设置，默认 6。不确定条形由 `motion` 决定运动方式：`sweep`（默认）让两段色条依次伸缩，每轮 1800ms；`bounce` 让三成宽的色块在槽内往返，单程 1600ms。圆环的伸缩与旋转分别按 1333ms 和 2222ms 的周期计算。动画直接触发 `CustomPainter` 重绘，不逐帧创建 Widget、painter 或执行布局。`RepaintBoundary` 隔离绘制，`TickerMode` 暂停帧调度。确定进度稳定后不持续请求帧。

## 文件分工

- [progress.dart](progress.dart)：组件构造、形状、运动方式和归一化读数。
- [state.dart](state.dart)：数值归一化、动画时钟、布局和内容插槽。
- [painter.dart](painter.dart)：轨道、缓冲层、完成层和不确定进度绘制。
