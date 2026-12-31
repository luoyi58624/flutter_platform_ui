# flutter_platform_ui 示例

[应用入口](lib/main.dart) 用 `App` 应用根样式。[按钮多态](lib/src/pages/platform_button/index.dart) 演示同一个 `Button` 如何切换桌面、移动和带波纹的移动实现。波纹直接使用 Android 包的 `Div.withRipple()`。

```sh
flutter pub get
flutter run -d windows
```

单独验证示例：`flutter test --no-pub`。

## 自己连接样式、事件和渲染

在 `example` 目录运行 `flutter run -t lib/main_engines.dart`。看[手工开关](lib/main_engines.dart)的 `_RenderToggle` 构造器：按住时变淡，松开后切换选中状态和文字，取消只撤销按压反馈。示例没有 `Div`，也没有 `setState`。

父级 `RenderProxyBox` 将 `EventEngin.onTapChanged` 交给 `StyleEngin.setStates`，将 `StyleEngin.onChanged` 交给子级 `RenderDiv.applyStyle`。事件根只安装在这个独立入口，**会接管整个 view 的原始指针**。只想计算样式或渲染快照时，不要安装事件根。

## RenderBox 事件

首页打开「RenderBox 事件」，或在 `example` 目录运行 `flutter run -t lib/main_event.dart`。
两种入口共用[自绘矩形](lib/main_event.dart)，按下变色，分别统计点击、右键和长按次数。

- 首页保留 Flutter 默认派发，由外层 `Scroll` 提交命中路径。
- 独立入口不依赖 `Div` 或 `Scroll`。先调用 `EventEngin.ensureInitialized()`，再用 `EventEngin.root` 接管整个 view。
  此时原始指针不再分发给 Flutter 的 `Listener` 和 `GestureDetector`，不能把它当作局部手势开关。

两种模式下，盒子都只绑定一次 `EventEngin(this, event)`，负责自身命中、更新 `input.event` 并同步挂载、脱离和销毁。
