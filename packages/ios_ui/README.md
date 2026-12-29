# ios_ui

在应用入口用 `ComponentProvider` 安装 `CupertinoComponents`。默认版本是 `.ios18`，不依赖设备系统版本。更新 `version` 即可切换已有按钮，无需更换按钮或重建整个应用。

| 按钮 | `.ios18` | `.ios26` |
| --- | --- | --- |
| `CupertinoButton` | 无底色的强调色文字 | 中性玻璃胶囊 |
| `CupertinoButton.filled` | 强调色填充、圆角矩形 | 强调色玻璃胶囊 |
| 按下时 | 淡化，松开后恢复 | 改变明暗并轻微放大 |

```dart
import 'package:flutter/widgets.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  runApp(
    WidgetsApp(
      color: const .new(0xffffffff),
      builder: (_, _) => ComponentProvider(
        components: const CupertinoComponents(version: .ios26),
        child: Center(
          child: Row(
            mainAxisSize: .min,
            children: [
              CupertinoButton(onTap: (_) => debugPrint('取消'), child: '取消'),
              const SizedBox(width: 12),
              CupertinoButton.filled(onTap: (_) => debugPrint('保存'), child: '保存'),
            ],
          ),
        ),
      ),
    ),
  );
}
```

已有导航器时，把 `ComponentProvider` 包在 `WidgetsApp.builder` 收到的导航子树外即可。若同时使用 Flutter 自带的同名按钮，请给导入添加前缀，如 `import 'package:ios_ui/ios_ui.dart' as ios;`。

- 与 `core_widgets` 的基础按钮共用指针、键盘和读屏行为。`event.onTap` 优先于 `onTap`；用 `disabled: true` 显式禁用，纯图标按钮用 `semanticLabel` 命名。
- `block: true` 占满可用宽度。普通和块级按钮的默认最小高度分别为 44 和 50。通过 `Tokens.button` 设置共享的 `ButtonThemeData`，通过 `ThemeType.primary` 设置强调色，单个按钮的 `style` 最后合并。
- 明暗跟随 `ThemeModeProvider` 或平台。iOS 26 以背景滤镜、内缘高光和阴影模拟玻璃材质，不调用 UIKit。高对比度模式改用实色，减少动态效果时取消按压缩放。
