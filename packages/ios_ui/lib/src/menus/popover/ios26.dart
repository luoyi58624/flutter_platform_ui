part of 'index.dart';

/// 无箭头的浮层更透明；带箭头的气泡使用单一填充以避免拼接缝。
const _PopupSkin _ios26 = (
  surfaceOpacity: .8,
  bubbleRadius: 24,
  bubbleOpacity: .96,
  tooltipArrow: false,
  tooltipRadius: 18,
  tooltipFilter: GlassSurface.fallback,
  reflections: GlassSurface.reflections,
);
