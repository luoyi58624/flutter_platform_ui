part of 'index.dart';

extension on IosFloatingToolbarState {
  /// 胶囊工具栏的折射随对应实例的着色器生命周期更新。
  _ToolbarSkin get _ios26 => (radius: 24, inset: 3, actionRadius: 21, filter: glassFilter);
}

/// 放大镜的高光覆盖在实际采样之上，不参与文字选区的命中。
const _LensSkin _lens26 = (
  width: 1.5,
  reflection: .new(borderRadius: .all(.circular(999)), boxShadow: GlassSurface.reflections),
);
