/// @docImport 'engin/engin.dart';
///
/// Style → [StyleEngin] → ResolvedStyle。第一个断点放在 [StyleEngin.evaluate]。
/// 一次解析用 [StyleEngin.resolve]，没有 Widget 树时用 [StyleEngin.resolveWith]；
/// 持续更新看 [StyleEngin.setStates] → `_commit`。
/// 首次解析 `Style(width: 48)`：[读取声明](engin/spec.dart) → [写入字段](engin/field_spec.dart)
/// → [构建结果](engin/builder.dart)。实际宽度由布局决定。
///
/// [独立求值](engin/README.md) · [Div 如何提交和渲染](README.md)
library;

export 'engin/engin.dart' show StyleEngin;
export 'engin/inherited_vars.dart' show InheritedVars;
export 'context.dart' show StyleContext;
export 'theme_mode.dart' show ThemeModeProvider, ThemeModeData;
export 'breakpoint.dart' show BreakpointProvider, BreakpointContextExt, BreakpointData;
