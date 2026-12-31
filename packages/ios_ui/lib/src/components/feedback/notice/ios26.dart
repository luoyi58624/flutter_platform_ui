part of 'index.dart';

/// 玻璃通知横幅沿边缘反光，短提示采用较轻的模糊。
const _NoticeSkin _ios26 = (
  bannerOpacity: .8,
  bannerRadius: 28,
  bannerShadow: GlassSurface.reflections,
  toastRadius: 24,
  toastFilter: GlassSurface.fallback,
);
