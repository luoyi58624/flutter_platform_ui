/// @docImport '../../style/engin.dart';
///
/// 样式引擎：[StyleEngin]。直接跳到 [StyleEngin.evaluate] 看样式如何计算。
/// 一次解析看 [StyleEngin.resolve]，交互更新看 [StyleEngin.setStates]。
/// Div 首挂：[接收父值](../render/binding.dart) `_attachStyle` →
/// [求目标、按需采样](../render/timeline.dart) `_reresolve` →
/// [提交当前帧](../render/div.dart) `_commitResolved`，布局时再确定实际宽高。
/// 下方的 `StyleContext` 只负责读取和订阅，不是引擎。[断点示例](README.md)
library;

export 'context.dart' show StyleContext;
