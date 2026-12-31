# Flutter Platform UI 文档

[core_widgets](docs/core_widgets/index.md)、[android_ui](docs/android_ui/index.md)、[win_ui](docs/win_ui/index.md)、[ios_ui](docs/ios_ui/index.md) 分别提供在线示例与同源代码。VitePress 根目录是本包下的 `docs/`。

## 运行

`docs` 是根 Pub Workspace 成员，与各组件包共享根锁文件。`el_docs` 开发依赖使用 [pubspec.yaml](pubspec.yaml) 中已有的本地路径 `../../el/packages/el_docs`，请先准备相邻的 `el` 仓库。使用项目对应 Flutter SDK 和 Node.js 22+。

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
| `flutter run` | 打开示例目录。底栏切换 Core、Android（Material 2 / 3）、iOS 和 Windows；示例按主题分组平铺，点行直接进入。宽屏显示预览 ID，可搜索标题、分组和 ID。加 `--route /divPosition` 可直达对齐示例 |
| `dart run tool/previews.dart --check` | 检查示例目录、代码分组、源码区段和示例用语 |
| `dart run tool/previews.dart --write` | 由注解更新独立 Flutter 目录 |
| `npm --prefix docs run docs:build` | 检查目录，编译 Flutter Web 预览和 VitePress |
| `npm --prefix docs run docs:preview` | 预览 `docs/.vitepress/dist/` |

要对照页面实测结果，运行 [Div、List、Grid 同源基准](../packages/benchmarks/README.md#docs-performance)。它会点击示例的 Run，核对表格读数，并记录滚动峰值帧增删了多少项。

## 添加示例

1. 在 [lib/examples](lib/examples) 相应目录编写示例，直接在同一文件里用 `@Preview` 标记公开、无必填参数的顶级函数，复用所属包的应用环境。函数名是 Markdown 引用的 ID，整个目录内不能重名。一个文件可以包含[多个入口](lib/examples/scroll/performance.dart)。预览标题、界面、代码和源码注释都用英文，避免 Flutter Web 为示例额外加载中文字体。
2. 在对应页面写一个标题、简短的中文操作提示和下面的预览块，直接引用实际运行的源码。`base_widgets` 先放默认用法，再放定制样式。新增页面时同步 [catalog.ts](docs/.vitepress/catalog.ts)，顶栏、侧栏和包内搜索共用这份目录。
3. 网页通过 [pubspec.yaml](pubspec.yaml) 的 `el_docs.entry: lib/examples` 递归发现入口，不需要集中注册。独立 Flutter 目录按注解的 `group` 区分平台，按 Markdown 页面归入主题卡片。增删或修改预览、移动页面引用后，在 `docs/` 执行 `dart run tool/previews.dart --write` 同步目录，再用 `dart run tool/previews.dart --check` 核对页面引用。补充 [交互测试](test/examples_test.dart)，并验证 [窄屏预览](test/widget_test.dart)。

例如在 [switch_track.dart](lib/examples/base_widgets/switch_track.dart) 中，与示例组件一起声明：

```dart
import 'package:flutter/widget_previews.dart' show Preview;

/// Paint the track and label together.
@Preview(name: 'Paint the track and label together', group: 'Base widgets', size: .new(640, 210))
Widget baseSwitchTrack() => const CoreExample(child: BaseSwitchTrackExample());
```

有状态的示例使用 `HookWidget`，局部订阅用 `HookBuilder`，纯展示组件保持无状态。用 `useMemoized` 创建自有控制器并用 `useEffect` 释放。

代码分组先放 `Usage`（调用、状态和回调），最后放 `Full example`（含导入的完整文件）。定制控件把样式和交互封装到独立组件，放在 `Implementation`；普通示例可以省略这一栏。多个用法按功能命名。用 `// #region usage` 和 `// #endregion usage` 这样的成对标记圈出实际运行的 Dart 代码，避免在 Markdown 中另写一份。

```md
<flutter-preview name="baseSwitchTrack">

::: code-group

<<< @/../lib/examples/base_widgets/switch_track.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/switch_track.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/switch_track.dart [Full example]

:::

</flutter-preview>
```

`expanded` 表示默认展开源码。不要手改 `lib/preview.g.dart`、`.vitepress/el_docs.mjs`、`public/flutter/` 和 `.dart_tool/el_docs/`。

只展示运行结果的压测可从 `.vitepress/theme/FlutterPreviewOnly.vue` 导入组件，写成 `<FlutterPreviewOnly name="divParticles" />`，不需要代码分组。它仍会检查预览 ID 是否存在、是否重复。
