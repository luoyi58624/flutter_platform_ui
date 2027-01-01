part of 'index.dart';

extension on AndroidFloatingToolbarState {
  /// 浮动操作栏使用不透明的高层表面，避免底下的选区文字透到命令上。
  Style _m3Surface(StyleContext vars) => .new(
    bgColor: vars.surfaceContainerHigh,
    color: vars.textColor,
    iconColor: vars.iconColor,
    borderRadius: .circular(24),
    clipBehavior: .antiAlias,
    boxShadow: AndroidShadow.menu,
    fontSize: 14,
    fontWeight: .w500,
    letterSpacing: .1,
  );
}
