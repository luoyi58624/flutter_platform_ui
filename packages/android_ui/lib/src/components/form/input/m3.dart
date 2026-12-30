part of 'index.dart';

extension on StyleContext {
  /// 填充框使用最高层表面和下划线，描边框保持透明。聚焦和校验逻辑共用。
  _FieldColors _m3Field(bool filled) => (
    fill: filled ? surfaceContainerHighest : const .new(0x00000000),
    edge: filled ? iconColor : outline,
    hint: iconColor,
  );
}
