# base_ui 示例

示例使用相邻目录中的 `platform_ui` 提供平台外观。在本目录创建 `pubspec_overrides.yaml`，然后运行 `flutter pub get`。Git 会忽略这个本地配置文件。

```yaml
dependency_overrides:
  base_ui:
    path: ..
  platform_ui:
    path: ../../platform_ui
```
