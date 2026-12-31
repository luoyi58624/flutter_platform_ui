part of 'index.dart';

/// 经典确认框从略大的尺寸收拢，破坏性确认突出取消按钮。
const _DialogSkin _ios18 = (
  curve: Curves.easeOutCubic,
  emphasizeCancel: true,
  padding: .zero,
  top: CupertinoDivider(),
  betweenRows: CupertinoDivider(),
  betweenColumns: CupertinoDivider(vertical: true),
);

extension on CupertinoDialogAction {
  /// 整行按钮以文字颜色和字重区分操作。
  Widget _classicButton(StyleContext vars, Color danger, bool enabled, void Function(TapEventDetails) press) => Div(
    autofocus: autofocus,
    disabled: !enabled,
    event: Button.wrapEvent(onTap: press),
    semantics: Button.wrapSemantics(disabled: !enabled, label: semanticLabel, onTap: press),
    style: .new(
      alignment: .center,
      widthFactor: 1,
      heightFactor: 1,
      minHeight: 44,
      padding: const .all(8),
      textAlign: .center,
      fontSize: 17,
      fontWeight: isDefaultAction ? .w600 : .w400,
      color: isDestructiveAction ? danger : vars.primary,
      cursor: SystemMouseCursors.click,
      onTap: .new(bgColor: vars.textColor.withValues(alpha: .16)),
      onDisabled: const .new(opacity: .45),
      onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -2)),
    ),
    child: child,
  );
}
