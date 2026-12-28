/// @docImport 'engin/engin.dart';
///
/// Style → [StyleEngin] → ResolvedStyle。第一个断点放在 [StyleEngin.evaluate]。
/// 一次解析用 [StyleEngin.resolve]，没有 Widget 树时用 [StyleEngin.resolveWith]；
/// 持续更新看 [StyleEngin.setStates] → `_commit`。
/// 默认继承下，`Style(width: 48)` 直接由 [_readDefaults](engin/spec.dart) 生成快照。
/// 加上变体再跟进[字段写入](engin/field_spec.dart)和[结果构建](engin/builder.dart)。实际宽度由布局决定。
///
/// [独立求值](engin/README.md) · [Div 如何提交和渲染](README.md)
library;

export 'engin/engin.dart' show StyleEngin;
export 'context.dart' show StyleContext;
export 'theme_mode.dart' show ThemeModeProvider, ThemeModeData;
export 'breakpoint.dart' show BreakpointProvider, BreakpointContextExt, BreakpointData;
