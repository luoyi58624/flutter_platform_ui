<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 环境、焦点与语义

```dart
import 'package:core_widgets/cores.dart';
```

参见[主题与宽度示例](./usage)和[读屏设置](./usage#semantics)。`Semantics` 的简写参数不能和 `properties` 同时使用。

## BreakpointProvider {#breakpointprovider}

按宽度提供响应式断点，只在所读档位的判断结果变化时通知消费者。 默认构造沿用最近作用域的宽度基准，根作用域使用窗口宽度；`BreakpointProvider.container` 以自身布局约束的 最大宽度为基准，供容器查询使用。只有作用域读取宽度，后代按所读档位订阅布尔结果，不订阅连续宽度。 `Div` 按样式中声明的 xs 到 xl 变体订阅对应档位，未声明响应式变体的视图不依赖此作用域。

继承 `flutter.StatelessWidget` 的成员；下列为本类型声明或覆写的接口。

| 声明 | 说明 |
| --- | --- |
| `const BreakpointProvider({Key? key, BreakpointData? data, required Widget child})` | 创建沿用祖先宽度基准的断点作用域，根作用域使用窗口宽度。 |
| `const BreakpointProvider.container({Key? key, BreakpointData? data, required Widget child})` | 创建以自身布局约束最大宽度为基准的断点作用域。 需要有限的布局宽度；内部使用 `LayoutBuilder`，不能放在需要固有尺寸或 dry layout 的父级中。 |
| `final BreakpointData? data` | 当前作用域的五档断点配置，null 时沿用最近作用域，根作用域使用默认上界。 |
| `final bool container` | 是否以自身布局约束的最大宽度为基准。 |
| `final Widget child` | 使用此响应式环境的子树。 |
| `static const int xsBit` | 极小档位的命中位。 |
| `static const int smBit` | 移动档位的命中位。 |
| `static const int mdBit` | 平板档位的命中位。 |
| `static const int lgBit` | 桌面档位的命中位。 |
| `static const int xlBit` | 大屏档位的命中位。 |
| `static const int allBits` | 全部五个档位的掩码。 |
| `static BreakpointData of(BuildContext context)` | 读取并订阅最近作用域的整组配置，没有作用域时返回默认上界。 |
| `static int matchOf(BuildContext context, int mask)` | 只订阅 `mask` 中的档位，返回这些档位当前的命中位。 一次调用登记整组档位，只有其中某档的判断结果变化才通知。没有作用域时按窗口宽度和默认上界判断， 此时订阅窗口尺寸。 |
| `Widget build(BuildContext context)` | 由 Flutter 构建作用域及其子树。 |

## BreakpointData {#breakpointdata}

五档响应式宽度上界，未指定的档位使用默认值。

::: details 展开 BreakpointData 的完整长签名与默认参数
```dart
const BreakpointData({
  double xs = 320,
  double sm = 640,
  double md = 1024,
  double lg = 1920,
  double xl = 2560,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `BreakpointData(…)` | 创建独立断点配置。 |
| `final double xs` | 极小设备的宽度上界。 |
| `final double sm` | 移动设备的宽度上界。 |
| `final double md` | 平板设备的宽度上界。 |
| `final double lg` | 桌面设备的宽度上界。 |
| `final double xl` | 大屏设备的宽度上界。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `int match(double width)` | 计算 `width` 不超过各档上界的命中位，位布局见 `BreakpointProvider.xsBit` 等常量。 |
| `bool ==(Object other)` | 比较是否相等。 |

## BreakpointContextExt {#breakpointcontextext}

独立断点注入的读取入口。

扩展于 `BuildContext`。

| 声明 | 说明 |
| --- | --- |
| `BreakpointData get breakpoint` | 最近作用域的整组断点配置，读取时订阅后续变化。 |
| `bool get xs` | 是否不超过极小断点，仅在该布尔结果变化时接收断点通知。 |
| `bool get sm` | 是否不超过移动断点，仅在该布尔结果变化时接收断点通知。 |
| `bool get md` | 是否不超过平板断点，仅在该布尔结果变化时接收断点通知。 |
| `bool get lg` | 是否不超过桌面断点，仅在该布尔结果变化时接收断点通知。 |
| `bool get xl` | 是否不超过大屏断点，仅在该布尔结果变化时接收断点通知。 |
| `bool get isMobile` | 是否处于移动端布局，与 `sm` 共用同一个订阅。 |
| `bool get isDesktop` | 当前宽度大于 sm 时为真。 |

## ThemeModeProvider {#thememodeprovider}

向后代注入明暗与主题切换的统一过渡。 `data` 中未指定的字段逐项继承祖先。根作用域默认跟随平台明暗，使用 `Duration.zero` 和 `Curves.linear`。注入内容支持 `InheritedTheme.captureAll`， 浮层保留打开位置的明暗与过渡。 `Div` 只在样式声明 onDark 变体时订阅明暗；切换当帧内重建的视图按 `switchingOf` 统一过渡。

继承 `flutter.StatelessWidget` 的成员；下列为本类型声明或覆写的接口。

| 声明 | 说明 |
| --- | --- |
| `const ThemeModeProvider({Key? key, required ThemeModeData data, required Widget child})` | 创建主题作用域。 |
| `final ThemeModeData data` | 当前作用域覆盖的主题配置。 |
| `final Widget child` | 使用此主题的子树。 |
| `static bool isDark(BuildContext context)` | 优先读取主题作用域，再订阅平台明暗。环境缺失不能默认为亮色。 |
| `static ThemeModeData? maybeOf(BuildContext context)` | 读取并订阅最近作用域补齐后的配置，没有作用域时返回 null。 |
| `static ThemeModeData? switchingOf(BuildContext context)` | 最近作用域在当前帧切换明暗时返回其配置，否则返回 null；不登记依赖。 供未订阅明暗、但在切换帧内重建的组件沿用同一组过渡参数。首次挂载与只修改过渡参数都不算切换。 |
| `Widget build(BuildContext context)` | 由 Flutter 构建作用域及其子树。 |

## ThemeModeData {#thememodedata}

局部主题配置，null 表示继承。

| 声明 | 说明 |
| --- | --- |
| `const ThemeModeData({Brightness? brightness, Duration? duration, Curve? curve})` | 创建 `ThemeModeData`。 |
| `final Brightness? brightness` | 当前作用域的亮度。 |
| `final Duration? duration` | 主题切换的统一过渡时长。 |
| `final Curve? curve` | 主题切换的统一过渡曲线。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `ThemeModeData merge(ThemeModeData other)` | 使用 `other` 中非空的字段覆盖当前配置。 |
| `bool ==(Object other)` | 比较是否相等。 |

## KeepFocusScope {#keepfocusscope}

在区域内点击空白或按压 Div 控件时，保持当前输入框的焦点和输入法连接。 将输入框和关联控件一起放在 `child` 中。点击其他输入框、键盘遍历和显式请求焦点仍可切换焦点。 输入框显式指定的 `tapRegionGroupId` 优先于区域的默认分组。

继承 `flutter.StatelessWidget` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 KeepFocusScope 的完整长签名与默认参数
```dart
static Widget wrapEditor({
  required Object groupId,
  required FocusNode editor,
  required Widget child,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `const KeepFocusScope({Key? key, required Widget child})` | 将输入框和关联控件放入同一焦点保持区域。 |
| `final Widget child` | 共享焦点保持区域的子树。 |
| `static Object? groupOf(BuildContext context)` | 返回最近区域的 `TapRegion` 分组，供关联浮层加入；区域外返回 null。 |
| `wrapEditor(…)` | **内部协作** · 在编辑器根节点标记焦点来源，沿用所在区域的分组。 |
| `static bool preservesFocus(BuildContext context, FocusNode target)` | **内部协作** · 供 Div 在指针按下时判断是否应保留当前编辑器的焦点。 |
| `Widget build(BuildContext context)` | 由 Flutter 构建作用域及其子树。 |

## Semantics {#semantics}

Div 的语义属性与语义树边界策略。

::: details 展开 Semantics 的完整长签名与默认参数
```dart
const Semantics({
  bool container = false,
  bool explicitChildNodes = false,
  bool exclude = false,
  bool mergeDescendants = false,
  bool blockUserActions = false,
  bool? blockPreviousSemantics,
  int? indexInParent,
  Locale? localeForSubtree,
  SemanticsProperties? properties,
  String? label,
  String? hint,
  String? value,
  SemanticsRole? role,
  bool? button,
  bool? link,
  Uri? linkUrl,
  bool? image,
  bool? header,
  bool? enabled,
  bool? selected,
  bool? checked,
  bool? toggled,
  bool? expanded,
  TextDirection? textDirection,
  VoidCallback? onTap,
  VoidCallback? onLongPress,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `Semantics(…)` | 创建视图语义声明。 便利参数（`label`、`button`、`onTap` 等）是 `properties` 的简写形态， 两者**互斥**：简单场景用便利参数，完整能力直接传 `SemanticsProperties`。 静态声明可写为 `const Semantics(label: '提交', button: true)`。 动态便利参数逐字段比较，避免内容相同的声明触发语义树更新。 |
| `final bool container` | 建立独立语义节点；Div 的容器边界覆盖可见盒，不包含外边距。 |
| `final bool explicitChildNodes` | 要求后代使用自己的语义节点。 |
| `final bool exclude` | 从语义树中排除当前节点及后代。 |
| `final bool mergeDescendants` | 将后代语义合并到当前独立语义节点。 |
| `final bool blockUserActions` | 屏蔽子树内与指针相关的语义操作。 |
| `final bool blockPreviousSemantics` | 屏蔽同一边界内先绘制的兄弟语义。 动态切换时始终传入当前布尔值，包含关闭时的 false，以保留子内容状态。 |
| `final int? indexInParent` | 当前节点在父语义子节点中的顺序。 |
| `final Locale? localeForSubtree` | 覆写子树的语言环境。 |
| `SemanticsProperties get properties` | Flutter 的完整节点语义属性。显式属性原样返回，便利参数仅在首次读取时转换。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `bool ==(Object other)` | 比较是否相等。 |

## SemanticsExt {#semanticsext}

复制与合并视图的语义树边界配置。

扩展于 `Semantics`。

::: details 展开 SemanticsExt 的完整长签名与默认参数
```dart
Semantics copyWith({
  Object? container,
  Object? explicitChildNodes,
  Object? exclude,
  Object? mergeDescendants,
  Object? blockUserActions,
  Object? blockPreviousSemantics,
  Object? indexInParent = $absent,
  Object? localeForSubtree = $absent,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `copyWith(…)` | 只复制树边界策略，不保留节点 properties 或便利参数。 |
| `Semantics merge([Semantics? other])` | other 为空时返回自身，否则合并边界策略，不复制节点属性。 |
