# 通用 Ripple 示例

这个目录包含一个独立的波纹实现和演示页：

- `ripple.dart`：通用的 `Ripple` widget。
- `m2_adapter.dart`：M2 对比模式适配器，直接调用 `android_ui` 的真实 M2 波纹。
- `page.dart`：演示页，已接入 example 的 `/ripple-demo` 路由和首页「通用波纹」入口。

**通用模式**只依赖 Flutter SDK 的 `widgets`、`gestures`、`services` 等官方库，不使用 `package:flutter/material.dart`、`material_ui`、`core_widgets`、`android_ui` 或本仓库的任何样式/事件体系。
**M2 对比模式**通过 `m2_adapter.dart` 使用 `android_ui` 的 `Div.withRipple(version: .m2)`，只用于在同一页面上观察真实 M2 波纹。

## 运行

在 `example/` 目录正常启动示例应用：

```bash
flutter run
```

首页「通用波纹」入口，或直接访问路由 `/ripple-demo`。

## 用法

波纹本身不接收颜色、圆角、透明度、形状等视觉参数。它从官方 widget 读取样式：

```dart
DefaultTextStyle(
  style: DefaultTextStyle.of(context).style.copyWith(color: const Color(0xffffffff)),
  child: ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: Ripple(
      onTap: () => print('tapped'),
      child: const ColoredBox(
        color: Color(0xff23324a),
        child: SizedBox(
          height: 56,
          child: Center(child: Text('点我')),
        ),
      ),
    ),
  ),
)
```

- **颜色**：读取当前 `DefaultTextStyle` 的前景色；用 `DefaultTextStyle` 改色即可。
- **形状/裁剪**：由祖先 `ClipRRect` / `ClipPath` 负责；波纹自身只裁剪到自己的矩形范围。
- **hover / 按压**：内置为当前文字色的 4% / 25%。
- **焦点环**：内置为当前文字色。
- **禁用**：`enabled: false`。

## API

| 参数 | 默认值 | 说明 |
|---|---|---|
| `child` | 必填 | 画在波纹下方的内容 |
| `onTap` | `null` | 点击/键盘/读屏激活回调；为 `null` 时只显示指针反馈 |
| `enabled` | `true` | 是否启用交互 |
| `autofocus` / `focusNode` | `false` / `null` | 键盘焦点 |

## 支持的能力

- 鼠标、触摸、触控笔按压；每个 pointer 独立维护一圈波纹。
- 多指同时按压、分别抬起或取消。
- 拖动超过 `kTouchSlop` 时取消当前波纹。
- hover 底色（当前文字色 4%）。
- 键盘焦点环；`Enter`、`Numpad Enter`、`Space` 从中心触发。
- 读屏点击（`Semantics.onTap`）同样有波纹。
- `enabled: false` 时不响应波纹、hover、焦点和点击。
- 跟随 `MediaQuery.disableAnimations`：减少动画时改为即时显示/消失，不播放扩散动画。
- 演示页右上角有深色 / 浅色背景开关，以及 **通用 / M2** 波纹开关；开关用官方 `AnimatedContainer`、`AnimatedAlign` 和本目录的 `Ripple` 实现，不依赖 Material `Switch`。
- 打开 **M2** 后，所有演示控件都会切到 `android_ui` 的真实 M2 波纹；切回 **通用** 则使用本目录的独立实现。

## 实现要点

- 用 `AnimationController` 管理每圈波纹的扩散、淡入、淡出；用 `CustomPainter` 在 `Stack` 上层绘制，不依赖 Material ink 层。
- 扩散 250ms、淡入 100ms、淡出 300ms、取消 75ms，曲线为 `Cubic(0, 0, 0.2, 1)`。
- 波纹中心从触点移动到控件中心，半径从目标半径的 30% 扩散到半对角线长度。
- 波纹画在 `child` 上方，所以 `ColoredBox` 等不透明内容不会盖住它；这也意味着波纹会给图标/图片着色。
- 没有 `Div` 依赖，也没有 `Style` 克隆；样式来源就是官方 `DefaultTextStyle` 和 `ClipRRect`。
- 不实现 Material 的双击、长按、右键等完整手势集合；`onTap` 只负责一次激活。
