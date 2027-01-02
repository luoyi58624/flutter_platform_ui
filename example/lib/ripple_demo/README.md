# 通用 Ripple 示例

这个目录包含一个完全独立的波纹实现和可运行示例：

- `ripple.dart`：通用的 `Ripple` widget。
- `page.dart`：只用 Flutter 官方 widget 搭的演示页，已接入 example 的 `/ripple-demo` 路由和首页入口。

实现只依赖 Flutter SDK 的 `widgets`、`animation`、`gestures`、`painting`、`rendering`、`services`，**不使用** `package:flutter/material.dart`、`material_ui`、`core_widgets`、`android_ui` 或本仓库的任何样式/事件体系。

## 运行

在 `example/` 目录正常启动示例应用：

```bash
flutter run
```

首页「通用波纹」入口，或直接访问路由 `/ripple-demo`。需要指定设备时加 `-d`，例如：

```bash
flutter run -d windows
```

## 用法

```dart
Ripple(
  onTap: () => print('tapped'),
  borderRadius: BorderRadius.circular(14),
  child: const ColoredBox(
    color: Color(0xff23324a),
    child: SizedBox(
      height: 56,
      child: Center(child: Text('点我')),
    ),
  ),
)
```

`Ripple` 会包住任意 `child`，把波纹画在 `child` 上方。因此 `ColoredBox`、`Image`、`DecoratedBox` 这类不透明内容不会遮住波纹，也不需要 `Material` 祖先或 `Ink` 改写。

## 支持的能力

- 鼠标、触摸、触控笔按压；每个 pointer 独立维护一圈波纹。
- 多指同时按压、分别抬起或取消。
- 拖动超过 `kTouchSlop` 时取消当前波纹。
- hover 底色（默认 4%）、键盘焦点环。
- `Enter`、`Numpad Enter`、`Space` 激活，从中心播放波纹。
- 读屏点击（`Semantics.onTap`）同样有波纹。
- 圆角矩形或任意 `ShapeBorder` 裁剪。
- 自定义波纹颜色、悬停颜色、透明度、圆角、形状、光标。
- 演示页右上角有深色 / 浅色背景开关；开关本身也是用官方 `AnimatedContainer`、`AnimatedAlign` 和本目录的 `Ripple` 实现的，不依赖 Material `Switch`。
- `enabled: false` 时不响应波纹、悬停、焦点和点击。
- 跟随 `MediaQuery.disableAnimations`：减少动画时改为即时显示/消失，不播放扩散动画。

## 参数

| 参数 | 默认值 | 说明 |
|---|---|---|
| `child` | 必填 | 画在波纹下方的内容 |
| `onTap` | `null` | 点击/键盘/读屏激活回调；为 `null` 时只显示指针反馈 |
| `enabled` | `true` | 是否启用交互 |
| `autofocus` / `focusNode` | `false` / `null` | 键盘焦点 |
| `color` | 当前文字色 | 波纹颜色 |
| `hoverColor` | 同 `color` | hover 颜色 |
| `opacity` | `0.25` | 按压波纹透明度 |
| `hoverOpacity` | `0.04` | hover 透明度 |
| `borderRadius` | `BorderRadius.zero` | 圆角裁剪 |
| `shape` | `null` | 任意 `ShapeBorder`，优先于 `borderRadius` |
| `clipBehavior` | `Clip.antiAlias` | 波纹/悬停裁剪方式 |
| `center` | `false` | 指针波纹是否总从中心开始 |
| `hitTestBehavior` | `HitTestBehavior.opaque` | 命中测试方式 |

## 实现要点

- 用 `AnimationController` 管理每圈波纹的扩散、淡入、淡出；用 `CustomPainter` 在 `Stack` 上层绘制，不依赖 Material ink 层。
- 扩散 250ms、淡入 100ms、淡出 300ms、取消 75ms，曲线为 `Cubic(0, 0, 0.2, 1)`。
- 波纹中心从触点移动到控件中心，半径从目标半径的 30% 扩散到半对角线长度。
- 没有 Material 的 `ColoredBox` 遮挡问题，因为覆盖层就在宿主内容之后、同一个 `Stack` 里。
- 没有 `InkFeature` 的 `Material` 祖先要求；但也不提供 Material ink 的“内容下方”语义，波纹会覆盖内容并给图标/图片着色。
- 没有引入 Material 的 `InkWell` 手势语义；`onTap` 只负责一次激活，不实现双击、长按、右键等完整手势集合。
