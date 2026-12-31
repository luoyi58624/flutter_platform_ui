part of 'index.dart';

/// 玻璃确认框从小到大弹出，操作间留出独立胶囊的间隙。
const _DialogSkin _ios26 = (
  curve: Curves.easeOutBack,
  emphasizeCancel: false,
  padding: .fromLTRB(12, 0, 12, 12),
  top: null,
  betweenRows: SizedBox(height: 8),
  betweenColumns: SizedBox(width: 8),
);

extension on CupertinoDialogAction {
  /// 默认及破坏性操作采用着色玻璃，普通操作保持中性。
  Widget _glassButton(Color danger, bool enabled, void Function(TapEventDetails) press) =>
      isDefaultAction || isDestructiveAction
      ? Button(
          variant: .flat,
          disabled: !enabled,
          autofocus: autofocus,
          semanticLabel: semanticLabel,
          style: .new(padding: const .all(8), bgColor: isDestructiveAction ? danger : null),
          onTap: press,
          child: child,
        )
      : Button(
          disabled: !enabled,
          autofocus: autofocus,
          semanticLabel: semanticLabel,
          style: const .new(padding: .all(8)),
          onTap: press,
          child: child,
        );
}
