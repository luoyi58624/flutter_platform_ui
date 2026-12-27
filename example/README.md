# flutter_platform_ui 示例

示例直接使用 `core_widgets` 的基础组件和内核，不依赖品牌组件库。[应用入口](lib/main.dart) 使用 `ComponentProvider` 安装默认 `Components`。

```sh
flutter pub get
flutter run -d windows
```

单独验证示例：`flutter test --no-pub`。

## RenderBox 事件

首页打开「RenderBox 事件」，或在 `example` 目录运行 `flutter run -t lib/main_event.dart`。
两种入口共用[自绘矩形](lib/main_event.dart)，按下变色，分别统计点击、右键和长按次数。

- 首页保留 Flutter 默认派发，由外层 `Scroll` 提交命中路径。
- 独立入口不依赖 `Div` 或 `Scroll`。先调用 `EventEngin.ensureInitialized()`，再用 `EventEngin.root` 接管整个 view。
  此时原始指针不再分发给 Flutter 的 `Listener` 和 `GestureDetector`，不能把它当作局部手势开关。

两种模式下，盒子都只绑定一次 `EventEngin(this, event)`，负责自身命中、更新 `input.event` 并同步挂载、脱离和销毁。
