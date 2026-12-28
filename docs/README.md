# Flutter Platform UI 文档

[Material 2](docs/material2_ui/index.md) 和 [Windows](docs/win_ui/index.md) 的安装指南与组件示例，以及 [Div 视图](docs/div/index.md)、[EventEngin 事件引擎](docs/event/index.md) 和 [Scroll 滚动](docs/scroll/index.md) 的指南和 API 参考。VitePress 根目录在本包的 `docs/`，不是仓库里的 `docs/plans/`。

## 运行

`docs` 是根 Pub Workspace 成员，与 `core_widgets`、`material2_ui`、`win_ui` 共享根锁文件。`el_docs` 开发依赖使用 [pubspec.yaml](pubspec.yaml) 中已有的本地路径 `../../el/packages/el_docs`，请先准备相邻的 `el` 仓库。使用项目对应 Flutter SDK 和 Node.js 22+。

在仓库根执行：

```powershell
flutter pub get
cd docs
npm ci --prefix docs
npm --prefix docs run docs:dev
```

最后一步等同于在文档包下执行 `dart run el_docs dev`。使用终端打印的 VitePress 地址，不要直接启动内部 Flutter web-server。已经启动的开发服务会监听 Markdown 和 Dart 修改。结束时在启动终端按 Ctrl+C。

| 在本包目录执行 | 用途 |
| --- | --- |
| `dart analyze lib test tool` | 检查预览、测试和文档工具 |
| `flutter test --no-pub` | 运行预览交互回归 |
| `flutter run` | 打开示例目录，点一个名称只运行这个示例。加 `--route /divPosition` 可直达对齐示例 |
| `dart run tool/api.dart --check` | 核对示例目录和 API 页是否与源码一致 |
| `dart run tool/api.dart --write` | 更新示例目录和 API 页，不覆盖手写指南 |
| `npm --prefix docs run docs:build` | 先检查 API 同步，再编译 Flutter 预览和 VitePress |
| `npm --prefix docs run docs:preview` | 预览 `docs/.vitepress/dist/` 静态产物 |

## 修改公开 API 时

1. 改动 Div、Div 的 Style、EventEngin、Scroll 或 PageView 相关声明时，给每个新增字段、方法和参数补上说明，包括默认行为、单位、可空语义和冲突条件。配置以使用它的模块为边界，不把其他组件的事件声明归入通用事件引擎。
2. 在 [tool/api.dart](tool/api.dart) 给新导出分配参考页。工具解析 `core_widgets` 的实际导出和声明来源，也读取生成的复制方法、枚举和扩展。优先维护源码 `///`；没有本地注释的 SDK 覆写和合成成员才在 [tool/notes.dart](tool/notes.dart) 中补充。参考页不展开 Dart/Flutter 自带的全部继承成员。
3. 运行 `dart run tool/api.dart --write`，审阅差异并一并提交。新增参数不能只改签名；需要解释交互规则的，同时改对应的手写页面和示例。构建检查不会替你验证文字语义。
4. 示例写在 [lib/examples](lib/examples)，在 [lib/preview.dart](lib/preview.dart) 通过 `@Preview` 标记无必填参数的入口，页面用 `flutter-preview` 加 Dart 源码引用。在 [test/widget_test.dart](test/widget_test.dart) 验证用户能实际操作。滚动示例的控制器和操作回归在 [test/scroll_test.dart](test/scroll_test.dart)。独立输入根只在独立应用入口初始化，不能在已有 binding 的预览中重新安装。
5. 增删或重命名示例后执行 `dart run tool/api.dart --write`。Flutter 目录和网页共用 `@Preview`，不要手改 `lib/preview.g.dart`。在 `lib/main.dart` 启动目录即可，不要把多个示例写进应用入口。
6. 模块、教程和参考页在 [catalog.ts](docs/.vitepress/catalog.ts) 按用途归类，不向顶栏追加模块。组件总览和侧栏共用目录，[API 索引](docs/api/types.data.mts) 自动读取参考页的类型锚点。

示例源码默认折叠。教程通常给第一个示例加上 `expanded`，例如 `<flutter-preview name="divBasic" expanded>`。性能测试等以操作为主的页面可以省略该属性。

代码块固定使用 One Dark Pro。高亮在 [config.mts](docs/.vitepress/config.mts) 的 `markdown.theme` 配置，底色在 [style.css](docs/.vitepress/theme/style.css) 设置。`.vitepress/el_docs.mjs`、`public/flutter/` 和 `.dart_tool/el_docs/` 由工具维护，不手改、不提交。

新增品牌示例时，在各自示例文件按需导入对应的工作区包。基础包不依赖文档包。
