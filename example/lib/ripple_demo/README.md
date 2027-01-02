# 通用 Ripple 示例

这个目录包含一个独立的波纹实现和演示页：

- `ripple.dart`：通用的 `Ripple` widget，当前 186 行。
- `m2_adapter.dart`：M2 对比模式适配器，直接调用 `android_ui` 的真实 M2 波纹。
- `page.dart`：演示页，已接入 example 的 `/ripple-demo` 路由和首页「通用波纹」入口。

**通用模式**只依赖 Flutter SDK 的 `widgets` 等官方库，不使用 `package:flutter/material.dart`、`material_ui`、`core_widgets`、`android_ui` 或本仓库的任何样式/事件体系。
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
- **按压强度**：内置为当前文字色的 25%。
- **禁用**：`enabled: false`。

## API

| 参数 | 默认值 | 说明 |
|---|---|---|
| `child` | 必填 | 画在波纹下方的内容 |
| `onTap` | `null` | 内部 GestureDetector 的点击回调；为 `null` 时只显示按压反馈 |
| `enabled` | `true` | 是否启用内部交互 |
| `follow` | `null` | 跟随 `LayerLink` 的 leader；配合 `CompositedTransformTarget` |
| `controller` | `null` | 外部 `RippleController`；提供后不再由 `Ripple` 自己监听点击 |

### RippleController

```dart
final controller = RippleController();

Ripple(controller: controller, child: ...);

// 独立热区：
controller.down(localPosition);
controller.up();
controller.cancel();
controller.dispose();
```

## 支持的能力

- 鼠标、触摸、触控笔按压；一次只维护一圈波纹。
- 按下扩散，按住保持；松手后淡出，取消时快速淡出。
- `RippleController` 可以由独立热区驱动。
- `follow` + `LayerLink` 让波纹跟随移动的滑块。
- `enabled: false` 时不响应波纹和点击。

## 演示页

- 右上角有深色 / 浅色背景开关，以及 **通用 / M2** 波纹开关。
- 通用模式包含：普通按钮、不透明 `ColoredBox`、圆形、**控制器 + 跟随滑块**、样式颜色、禁用。
- M2 模式只显示基础按钮、`ColoredBox`、圆形、样式颜色和禁用；控制器/跟随属于通用实现的扩展，M2 对比时先隐藏。

## 实现要点

- 两个 `AnimationController`：扩散 250ms、淡入 100ms；松手后等扩散完成再淡出 300ms，取消时 75ms。
- 按住时扩散到终态后保持；短按也会先完成扩散再淡出。
- 波纹中心从触点移动到控件中心，半径从目标半径的 30% 扩散到半对角线长度。
- 波纹画在 `child` 上方，所以 `ColoredBox` 等不透明内容不会盖住它；这也意味着波纹会给图标/图片着色。
- 没有 `Div` 依赖，也没有 `Style` 克隆；样式来源就是官方 `DefaultTextStyle` 和 `ClipRRect`。
- 为了把实现压在 200 行内，没有加入多指、hover、focus、键盘激活、指示器定位和 reduced motion；这些是额外的功能，不是波纹动画本身。
