part of 'index.dart';

extension on StyleContext {
  /// 数据菜单、下拉选择、右键和多级子菜单共用同一层表面。
  Style get _m3Panel => Style(bgColor: surfaceContainer, fontWeight: .w400, boxShadow: AndroidShadow.button);
}
