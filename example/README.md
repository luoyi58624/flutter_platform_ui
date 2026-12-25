# flutter_platform_ui 示例

工作区 UI 包只依赖 `../packages/material2_ui`。[main.dart](lib/main.dart) 在启动前安装 Material 2 选区实现，页面不访问底层私有库。

```sh
flutter pub get
flutter run -d windows
```

单独验证示例：`flutter test --no-pub`。移动端分享、外部链接及系统文本处理还需在目标设备上验证。
