/// @docImport 'engin.dart';
///
/// 样式计算：Style → [StyleEngin] → ResolvedStyle。第一个断点放在 [StyleEngin.evaluate]。
/// 一次解析走 [StyleEngin.resolve] 或 [StyleEngin.resolveWith]；持续更新走 [StyleEngin.setStates] → `_commit`。
/// 首次解析 `Style(width: 48)`，跟进 [读取声明](spec.dart) `_read` →
/// [写入字段](field_spec.dart) `write` → [构建结果](builder.dart) `build`。实际宽度由布局决定。
///
/// [声明和结果](../../styles/style/index.dart) · [Div 如何使用结果](../div/style/index.dart) · [用例](README.md)
library;

export 'engin.dart' show StyleEngin;
export 'inherited_vars.dart' show InheritedVars;
export 'breakpoint.dart' show BreakpointProvider, BreakpointContextExt, BreakpointData;
export 'theme_mode.dart' show ThemeModeProvider, ThemeModeData;
