/// 样式入口。只导出样式、配置及其构建接口，不转导组件或 Flutter 的同名类型。
///
/// 与 Flutter 的绘制类型一起使用时，可用 `as style` 区分 Border、Transform 等名称。
library;

export 'src/styles/index.dart';
export 'src/styles/base/index.dart';
export 'extensions.dart' show StyleLoadingExt, StyleTapExt;
