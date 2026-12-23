# ElIcon

从 `package:base_ui/base_ui.dart` 导入。按资源来源选择构造函数：

```dart
const ElIcon(Icons.home);
const ElIcon.iconify('mdi:home');
const ElIcon.iconify('lucide:settings', size: 20, color: Color(0xff409eff));
const ElIcon.iconify('logos:flutter', size: 32);
const ElIcon.svg(
  '<svg viewBox="0 0 24 24"><path fill="currentColor" d="M12 2L22 22H2Z"/></svg>',
  size: 20,
);
const ElIcon(null, size: 20); // 仅占位
```

默认构造只接收 `IconData?`。旧版的 `ElIcon('mdi:home')` 请迁移到 `ElIcon.iconify('mdi:home')`，读取名称用 `icon.name`。
`ElIcon.iconify` 接收 [Iconify](https://icon-sets.iconify.design/) 的 `图标集:图标名`，两段名称只允许小写字母、数字和短横线，不接收 URL。
`ElIcon.svg` 接收完整的 SVG 源码，不是路径数据 `d` 或文件名。源码随 Dart 代码提供，首次使用时编译，相同内容共享内存缓存；即使使用 `const`，也不会交给 `el_gen` 下载或单独打包。
普通 `ElView(child: 'mdi:home')` 仍然显示文字；需要图标时传 `ElIcon.iconify('mdi:home')`。

## 平台图标

通过 `ElComponentProvider.of(context).icons` 读取当前组件预设的返回、关闭、搜索等图标。

```dart
import 'package:base_ui/base_ui.dart';

ElView closeIcon(BuildContext context) => ElView(child: ElComponentProvider.of(context).icons?.close);
```

[ElPlatformIcons](platform_icon.dart) 定义各操作的含义。`ElComponents.icons` 默认按 `isDesktop` 选择图标集，也可以直接指定 `const ElPlatformIcons.desktop()`（Fluent 16px 线框图标）或 `const ElPlatformIcons.mobile()`（[Ionicons](https://ionic.io/ionicons)）。两套预设都返回 `const ElIcon.iconify`，可以直接传给 [ElView](../div/README.md#图标与文本)。实际显示尺寸由 `ElStyle.iconSize` 控制。

当前 `el_gen 0.0.9` 只会自动扫描旧版 `el_ui` 的预设。使用 `base_ui` 时，未打包的图标首次显示需要联网加载。

## 尺寸和配色

- 与字体图标一样，默认继承 `ElStyle.iconSize` 和 `iconColor`。可用 `size`、`color` 单独指定，再由 `style` 覆盖。设置 `applyTextScaling: true` 可跟随系统文字缩放。
- 单色 SVG 跟随图标色，混色 SVG 只替换 `currentColor`，固定颜色的品牌图标保留原色。导航类 SVG 可通过 `matchTextDirection: true` 跟随 RTL 镜像。字体图标使用 `IconData.matchTextDirection`，字体轴仅对字体图标生效。
- 加载前后使用相同的正方形占位。可以通过 `placeholder` 和 `error` 提供自定义组件，默认留空。

```dart
ElIcon.iconify(
  menu.icon,
  size: 20,
  placeholder: const ElIcon(Icons.more_horiz),
  error: const ElIcon(Icons.help_outline),
);
```

## 自定义后端

**全应用镜像。** 如果后端提供兼容 Iconify 的 SVG 路径，在宿主 `pubspec.yaml` 的 `el_gen:icons` 转换器上设置 `args`。模板由 `el_ui` 提供，不用创建 JSON 文件：

```yaml
flutter:
  assets:
    - path: packages/el_ui/assets/el_icons.json
      transformers:
        - package: el_gen:icons
          args:
            - base-url=https://icons.example.com/v1
```

旧版接入请将 `path` 改为上面的包资源路径，把 JSON 的 `baseUrl` 改成 `args` 下的 `base-url=地址`，删除宿主的 `assets/el_icons.json` 后重新构建。

`ElIcon.iconify('mdi:home')` 对应 `https://icons.example.com/v1/mdi/home.svg`。Debug、发布构建的下载以及运行时缺失的图标都使用同一地址。若使用内置图标预设，镜像还需提供移动端的 `ion` 和桌面端的 `fluent` 图标集。根地址可包含路径，不能包含凭据、查询参数或片段。不要把密钥放进应用资源。

**自定义接口。** 如果服务需要鉴权、返回 JSON 或使用自己的 URL 规则，给 `ElIcon.iconify` 传入稳定的回调：

```dart
ElIcon.iconify('company:report', loader: iconService.loadSvg);
```

`loadSvg` 的签名是 `Future<String> loadSvg(String name)`，接收 `company:report`，返回完整的 SVG 字符串。相同回调和名称合并请求、复用内存缓存；切换租户或数据源时使用新的回调。此模式跳过构建收集、包内图标和默认下载器，失败或超时只显示 `error`，不会向公共服务重试。需要持久化时由回调自行处理。

## 打包静态图标

未传自定义 `loader` 时，`const` 决定收集哪些 Iconify 图标，**名称决定运行时复用哪一份资源**。例如：

```dart
const ElIcon.iconify('mdi:home');                       // 收集
const Row(children: [ElIcon.iconify('lucide:user')]);  // 常量上下文，也收集
ElIcon.iconify('mdi:account');                         // 即使参数是字面量，也不主动收集
ElIcon.iconify(menu.icon);                             // 值为 mdi:home 时直接使用包内图标
```

宿主应用只需配置一次 [Flutter 资源转换器](https://docs.flutter.dev/ui/assets/asset-transformation)。
将以下配置合并进宿主应用的 `pubspec.yaml`（本仓库 `example` 已配置）。直接引用 `el_ui` 的包资源，不要复制模板到应用目录：

```yaml
dev_dependencies:
  el_gen: ^0.0.9

flutter:
  assets:
    - path: packages/el_ui/assets/el_icons.json
      transformers:
        - package: el_gen:icons
```

执行 `flutter pub get` 后正常 `flutter build` 即可，无需执行 `build_runner`。源文件保持不变，只有构建产物会被替换。
要检查实际收集的图标名、理解预设扫描范围或排查离线构建，见 [el_gen 图标打包](https://pub.dev/packages/el_gen#图标打包)。

- Release / Profile 构建分析宿主 `lib/` 下的 Dart 源码，按实际的 `ElIcon.iconify` 构造和常量值去重。宿主导入或导出 `el_ui/components.dart` 或 `el_ui/raw_components.dart` 时，还会收集内置桌面预设中的 `const ElIcon.iconify`。不扫描整个依赖树或测试目录，也不依赖最终的代码裁剪结果。
- 首次构建从 Iconify 下载，后续构建复用 `.dart_tool/el_gen/icons/` 中的 SVG。删除该目录可强制更新；全新 CI 环境需要联网或恢复此缓存。静态图标下载或编译失败时构建会报出图标名，不会悄悄退回在线加载。
- 单色和固定配色图标编译为矢量字节，混合使用 `currentColor` 和固定颜色的图标保留 SVG，以便运行时按主题换色。三者均无需在运行时访问 Iconify。
- Debug 构建跳过扫描和下载，方便热重载。未配置转换器的应用也保留原有按需加载行为。

## 绘制与缓存

`ElIcon` 将字符串图标转换成内部矢量载荷，不改变 `ElView` 对普通字符串的解释。[IconEngine](../../../views/view/icon/engine.dart) 按继承的图标尺寸预留空间，等比居中绘制。只有显式传入的 `placeholder` 或 `error` 在需要时才会挂载为子组件。默认情况下，图标就绪只请求重绘，不重建子树。

- [ElIcon 加载器](loader.dart) 负责名称校验、后端选择、查包、下载和请求合并。`ElView` 不依赖 Iconify，只通过 [VectorIconSource](../../../views/view/icon/resource.dart) 获取通用矢量资源。包内的 `vec` 可直接解码，原始 SVG 先由 `vector_graphics_compiler` 编码，再由 `vector_graphics` 解码成绘制指令。
- [绘制缓存](../../../views/view/icon/cache.dart) 最多保留 128 条记录。同一单色图标在不同尺寸和颜色下复用同一张 `Picture`，仅在绘制时着色。混色图标按 `currentColor` 区分，换色时保留上一帧，固定颜色不受影响。
- 单色图标第一次按某个尺寸绘制时直接画矢量。相同物理尺寸（布局尺寸 × 屏幕像素比）再次出现时，复用一张 `ui.Image` 透明度蒙版，直接在 `drawImageRect` 时着色。悬停换色、RTL 镜像和同名图标共用蒙版，不再逐个创建离屏图层。
- 每张 `Picture` 最多记录 3 个最近使用的尺寸。长边超过 128 物理像素、固定色或混色图标始终按矢量绘制。淘汰尺寸时释放对应蒙版；淘汰整条记录时，等最后一个宿主释放引用后再销毁 `Picture` 和剩余蒙版。

## 联网与缓存

默认加载器只在包内没有有效名称时按需向配置的服务请求 SVG，未指定镜像时使用 `api.iconify.design`，不会将整个图标库打包进应用。
同名请求合并，内存最多缓存 128 个图标。原生平台复用 `ElImageView` 的磁盘缓存（有效期 7 天，刷新失败时可回退到旧文件）；Web 使用浏览器的 HTTP 缓存。
名称无效、请求失败或 SVG 解析失败时显示 `error`。首次离线可用的导航和操作可以选用本地 `IconData` 或已打包的 Iconify 图标。

宿主应用需要网络权限：Android 发布包检查 `android.permission.INTERNET`，启用了沙盒的 macOS 应用检查 `com.apple.security.network.client`。选用图标集时请查看其授权说明。
