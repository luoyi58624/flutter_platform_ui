# getVar 与 Flutter 官方继承 API 的重复读取

[读取基准](div_get_var_test.dart) · [共用变量表和继承组件](injection_fixture.dart) · [更新时的整帧对照](INDEX.md)

在这四轮测试中，复用 `StyleContext` 读取一个已订阅的键，耗时高于 `InheritedWidget` 整表订阅，低于 `InheritedModel` 按键订阅。整表订阅一次后可以连续查表；这里的 `depend` 每次都调用订阅 API，不能据此推算一次构建读多个键或变量更新时的成本。

## 结果

2026-12-26，内核 `2b9474d`，Windows x64 / Ryzen 7 5800H，Flutter 3.50.3 / Dart 3.14.3，无头 flutter_tester，Debug/JIT，关闭语义，单并发。

四个独立进程分别以正、反、正、反顺序起跑，进程内逐轮交替。每格是 **10,000 次读取的 P50 / P95（µs）**。末列将各轮批次 P50 除以读取次数后取范围，不是单次延迟的分位数。

| 路径 | 正 1 | 反 1 | 正 2 | 反 2 | 折算 ns/次 |
|---|---:|---:|---:|---:|---:|
| `map`：直接查 Map | 211 / 261 | 217 / 239 | 211 / 238 | 205 / 255 | 20.5–21.7 |
| `getElement`：`getElementForInheritedWidgetOfExactType` 后取 widget | 413 / 462 | 411 / 446 | 403 / 526 | 427 / 465 | 40.3–42.7 |
| `getWidget`：`getInheritedWidgetOfExactType` | 452 / 644 | 456 / 664 | 458 / 523 | 483 / 770 | 45.2–48.3 |
| `depend`：`dependOnInheritedWidgetOfExactType`（整表） | 704 / 847 | 724 / 861 | 727 / 850 | 810 / 1172 | 70.4–81.0 |
| `model`：`InheritedModel.inheritFrom`（按键） | 1414 / 1667 | 1624 / 1808 | 1485 / 1760 | 1708 / 2342 | 141.4–170.8 |
| `cached`：复用 `StyleContext` 调 `getVar`（按键） | 930 / 962 | 994 / 1095 | 909 / 970 | 967 / 1227 | 90.9–99.4 |
| `of`：每次 `Div.of(context).getVar`（按键） | 1219 / 1472 | 1300 / 1462 | 1174 / 1411 | 1219 / 1590 | 117.4–130.0 |
| `missing`：复用 `StyleContext` 查缺失键 | 873 / 1021 | 877 / 1077 | 864 / 943 | 876 / 1143 | 86.4–87.7 |

- 在同一棵树上给 Div、InheritedWidget 和 InheritedModel 传入同一份 13 键表。1,000 个组件在构建时分别向三者订阅，计时只用第一个组件的 context。
- 除 `missing` 外，所有路径都取到 `#textColor` 对应的整数；`getElement` 和 `getWidget` 包含查表，但调用本身不登记依赖。`cached` 复用的是视图，不是变量值。Debug 下 `Div.of` 还会检查宿主是否存在。
- 每条路径预热 7 批、保留 21 批。计时包含循环、闭包调用和累加，停表后校验结果。不含首次订阅、通知和重建，不代表 Release 真机耗时。

## 复测

在 `packages/benchmarks` 完成 `flutter pub get` 后，用 PowerShell 执行。输出 `GETVAR` 中的 `batchUs` 对应上表。

```powershell
$oldCase, $oldN, $oldMode = $env:VAR_CASE, $env:VAR_N, $env:VAR_MODE
try {
  $env:VAR_CASE = 'reads'
  $env:VAR_N = '1000'
  foreach ($mode in 'default','reverse','default','reverse') {
    $env:VAR_MODE = $mode
    flutter test --no-pub --no-test-assets --concurrency=1 -r expanded test/src/cores/div/get_var/div_get_var_test.dart
    if ($LASTEXITCODE -ne 0) { throw "reads / $mode 失败" }
  }
} finally {
  $env:VAR_CASE, $env:VAR_N, $env:VAR_MODE = $oldCase, $oldN, $oldMode
}
```
