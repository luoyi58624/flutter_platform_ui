# 可复现的实测：只设置全局实例，旧按钮会怎样

[改动边界](00-scope.md) · [三端差异](02-families.md) · [验收要求](04-migration.md)

**这不是迁移完成的测试。** 在 `267bdf94` 对应的正式库上，用本地 Flutter Widget 测试跑了 6 个不同配置，每个配置独立进程，使用的就是各包现有实现。只在临时目录放测试，没有修改产品或仓库测试。它回答两个问题：

1. 在 main 首次设置 `Components.instance`，根为 [App](../../../../packages/core_widgets/lib/src/cores/component/components.dart#L41)，没有局部 [ComponentProvider](../../../../packages/core_widgets/lib/src/cores/component/components.dart#L12)，直接挂一个现有品牌按钮能否成功？
2. 给同一品牌额外包一层相同实例的局部 Provider 后能否挂载？同样的字符，基础按钮和对应的成品按钮是否已经等价？

## 观察

宽 × 高为本次测试渲染的逻辑像素。`A` 是唯一内容，Center 放松尺寸约束。这里不断言宽高，不把测试字体下的结果当成设计规格。Windows 没有额外包 WinFluent。

| 配置 | App 下的 Base Button | App 下的品牌按钮 | 再包局部 Provider 的品牌按钮 | 本次耗时 |
| --- | ---: | ---: | ---: | ---: |
| Android M2 | 14 × 36 | 64 × 36 | 64 × 36 | 8.42 s |
| Android M3 | 14 × 40 | 64 × 40 | 64 × 40 | 8.23 s |
| iOS 18 | 17 × 44 | 抛 FlutterError | 49 × 44 | 3.86 s |
| iOS 26 | 17 × 44 | 抛 FlutterError | 49 × 44 | 4.24 s |
| Windows 7 | 40 × 36 | 92 × 24 | 92 × 24 | 4.96 s |
| Windows 10 | 42 × 36 | 92 × 24 | 92 × 24 | 4.48 s |

- **不能把读到预设等同于已经构造品牌按钮。** Android 的普通 Button 高度受到 Tokens.button 影响，但实际宽度与 AndroidButton 不同。Windows 的普通 Button 也没有自动应用 WinButton 的尺寸。不要只凭看到颜色或高度变化，就宣布 State 分派成功。
- **iOS 两个版本的失败都已复现。** 异常为「请在应用入口通过 ComponentProvider 安装 CupertinoComponents。」测试明确断言了这条错误，且有 Provider 的对照组成功。所以“6 个测试通过”意为记录的现状可复现，**不是**六组都支持仅全局安装。正式目标应另立成功断言，不能把当前异常当验收结果。
- **能挂载不代表效果正确。** 没有测点击、键盘、读屏、暗色、RTL、动画、透镜、波纹、热区、性能或真机。测试里的 iOS 18/26、Win7/10 是库的设计版本，不是运行测试的操作系统。
- 每个进程都在 10 秒限制内结束，跟踪到的本次测试进程和 flutter_tester 余量均为 0。

## 出现差异的代码

1. [App 只安装根样式](../../../../packages/core_widgets/lib/src/cores/component/components.dart#L49)，并不向子树安装局部组件对象。[ComponentProvider.of](../../../../packages/core_widgets/lib/src/cores/component/components.dart#L29) 可以回退全局，maybeOf 不会。
2. [Android 版本判断](../../../../packages/android_ui/lib/src/app/index.dart#L52) 和 [Windows 外观选择](../../../../packages/win_ui/lib/src/components/skin/index.dart#L19) 走 of；Windows 还读取局部 Fluent、明暗、对比度和强调色。
3. [CupertinoComponents.of](../../../../packages/ios_ui/lib/src/app/index.dart#L39) 只检查局部作用域。[ControlSkin.of](../../../../packages/ios_ui/lib/src/components/skin/index.dart#L32) 依赖这条路径。另一个 [GlassSurface._prepareLens](../../../../packages/ios_ui/lib/src/components/skin/glass.dart#L55) 则自行查 maybeOf 并可能直接返回。最后一条来自源码，不是本测试观测到的透镜效果。
4. [已有 iOS 按钮测试](../../../../packages/ios_ui/test/button_test.dart#L28) 还要求完全没有安装 iOS 预设时提示错误。若未来允许正确的全局 iOS 实例，仍要区分“全局安装了 iOS”和“根本没装 iOS”，不能静默选择版本。

## 复现方式

在本次专属 `D:\.temp\<id>\` 目录准备下面一份文件，按表替换导入包名和三个常量，保存为独立的 `*_test.dart` 文件。在 `example` 目录使用工作区已有包配置，每次单独运行 `flutter test --no-pub --reporter=expanded <绝对路径>`。遵守仓库的进程归属记录、10 秒上限、超时清理和复查要求。不要给正式库添加 reset，不能在同一 isolate 中反复设置实例。

| 版本 | 末行 import 用的包名 | design | needsProvider | explicit |
| --- | --- | --- | --- | --- |
| Android M2 | `android_ui` | `ui.AndroidComponents(version: .m2)` | `false` | `ui.AndroidButton(child: 'A')` |
| Android M3 | `android_ui` | `ui.AndroidComponents(version: .m3)` | `false` | `ui.AndroidButton(child: 'A')` |
| iOS 18 | `ios_ui` | `ui.CupertinoComponents(version: .ios18)` | `true` | `ui.CupertinoButton(child: 'A')` |
| iOS 26 | `ios_ui` | `ui.CupertinoComponents(version: .ios26)` | `true` | `ui.CupertinoButton(child: 'A')` |
| Windows 7 | `win_ui` | `ui.WinComponents(win7: true)` | `false` | `ui.WinButton(child: 'A')` |
| Windows 10 | `win_ui` | `ui.WinComponents(win7: false)` | `false` | `ui.WinButton(child: 'A')` |

```dart
import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart' as ui;

void main() {
  const design = ui.CupertinoComponents(version: .ios18);
  const needsProvider = true;
  const explicit = ui.CupertinoButton(child: 'A');
  Components.instance = design;
  testWidgets('current brand button with global App and with local provider', (tester) async {
    Widget scene(Widget child) => App(
      child: MediaQuery(
        data: const .new(),
        child: Directionality(textDirection: .ltr, child: Center(child: child)),
      ),
    );
    await tester.pumpWidget(scene(const Button(child: 'A')));
    expect(tester.takeException(), isNull);
    expect(find.byType(Button), findsOneWidget);
    final baseSize = tester.getSize(find.byType(Button));
    await tester.pumpWidget(scene(explicit));
    final error = tester.takeException();
    if (needsProvider) {
      expect(error, isA<FlutterError>().having((e) => e.message, 'provider', contains('CupertinoComponents')));
      debugPrint('global: ${(error as FlutterError).message}');
    } else {
      expect(error, isNull);
      expect(find.byType(Button), findsOneWidget);
      debugPrint('global: ${tester.getSize(find.byType(explicit.runtimeType))}');
    }
    await tester.pumpWidget(scene(const ComponentProvider(components: design, child: explicit)));
    expect(tester.takeException(), isNull);
    expect(find.byType(Button), findsOneWidget);
    final explicitSize = tester.getSize(find.byType(explicit.runtimeType));
    debugPrint('base: $baseSize; with provider: $explicitSize');
  });
}
```

## 未来验收时如何改断言

- 上述程序保存的是**旧代码**的事实。它要求品牌控件内部恰好还有一个旧 Button；这条只能用于复现，不能要求新代码保留递归调用。
- 迁移后用单独测试验证：主入口只声明一个 Button，得到预期的真实平台 State；只有一个可激活节点。普通更新沿用该 State，换回调生效、旧语义回调不误触。
- 仅全局 iOS 的用例届时应成功，不继续断言抛错。保留无安装和错误品牌用例。若产品不再支持局部品牌安装，在删掉此对照之前需把原来靠局部预设验证的行为迁至对应独立入口。
- 另检查禁用、选中、明暗和尺寸变化。不能拿这里的六个宽高当作全部金图。

## 与最初类型试验的区别

前一轮还使用仅有字符串内容的临时 Button，验证“同一份全局实例、工厂每次返回新 State、普通更新不重建、无品牌可退回 Base”。那是类型与生命周期的隔离试验，不是品牌控件改造。上面这六组没有该替身，所以能暴露预设安装的差异。历史记录见[原方案](../platform-button.md)。
