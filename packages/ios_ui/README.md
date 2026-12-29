# ios_ui

在应用入口用 `ComponentProvider` 安装 `CupertinoComponents`。默认版本是 `.ios18`，不依赖设备系统版本。更新 `version` 即可切换整棵子树的外观，无需替换控件。

| 按钮 | `.ios18` | `.ios26` |
| --- | --- | --- |
| `CupertinoButton` | 无底色的强调色文字 | 中性玻璃胶囊 |
| `CupertinoButton.filled` | 强调色填充、圆角矩形 | 强调色玻璃胶囊 |
| 按下时 | 淡化，松开后恢复 | 亮斑跟随触点，轻微放大并回弹 |

## 常用控件

| 组件 | 用途 |
| --- | --- |
| `CupertinoSwitch` | 点击或横拖切换，异步确认期间显示加载状态 |
| `CupertinoSlider` | 单值调节，支持连续或按步长调节、键盘和读屏操作 |
| `CupertinoSegmentedControl<T>` | 在一组 `ButtonGroupItem<T>` 之间单选，支持逐项禁用 |
| `CupertinoActivityIndicator` | 八段加载指示器，支持暂停、自定义颜色、半径和读屏描述 |
| `CupertinoTextField` | 单行、密码与多行编辑，支持前后缀、长度限制和清除按钮 |
| `CupertinoSearchTextField` | 带放大镜和清除按钮的搜索框，支持键盘确认 |
| `CupertinoNavigationBar` | 居中标题、自动返回或关闭按钮、状态栏安全区 |
| `CupertinoTabBar` | 受控的底部标签栏，支持选中图标和单项禁用 |
| `CupertinoActionSheet` | 通过 `show<T>` 弹出底部操作菜单，选中返回业务值，取消返回 null |

开关、滑块、分段选择器和输入框用 `value` 设置初值，或传 `modelValue` 双向绑定；用 `disabled` 禁止交互。iOS 18 的开关与滑块采用圆形滑钮，iOS 26 改为胶囊形，按住时呈现玻璃效果。切换预设保留当前值。

交互示例：[编辑与搜索](../../docs/docs/ios_ui/fields.md) · [导航与标签](../../docs/docs/ios_ui/navigation.md) · [操作菜单](../../docs/docs/ios_ui/action_sheet.md)。

## 运行示例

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

已有导航器时，把 `ComponentProvider` 包在 `WidgetsApp.builder` 收到的导航子树外即可。若同时使用 Flutter 自带的同名控件，请给导入添加前缀，如 `import 'package:ios_ui/ios_ui.dart' as ios;`。

- 与 `core_widgets` 的基础按钮共用指针、键盘和读屏行为。`event.onTap` 优先于 `onTap`；用 `disabled: true` 显式禁用，纯图标按钮用 `semanticLabel` 命名。
- `block: true` 占满可用宽度。普通和块级按钮的默认最小高度分别为 44 和 50。通过 `Tokens.button` 设置共享的 `ButtonThemeData`，通过 `ThemeType.primary` 设置强调色，单个按钮的 `style` 最后合并。
- 明暗跟随 `ThemeModeProvider` 或平台。iOS 26 的普通玻璃透出背景色，强调色玻璃保留更浓的着色。在支持 `ImageFilter.shader` 的设备上，默认胶囊使用包内着色器折射背景边缘；其他平台保留模糊、透色和方向性高光。效果由 Flutter 绘制，不调用 UIKit。
- 高对比度模式改用实色，减少动态效果时关闭缩放和跟手光斑，保留按压明暗反馈。
