import '../../../../flutter_widgets.dart';

/// 弹层退场期间阻止后代重新显示操作控件。
class SelectionChromeSlotHost extends StatelessWidget {
  const SelectionChromeSlotHost({super.key, this.enabled = true, required this.child});
  final bool enabled;
  final Widget child;

  static bool allows(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Permit>()?.enabled ?? true;

  @override
  Widget build(BuildContext context) => _Permit(enabled: enabled && allows(context), child: child);
}

class _Permit extends InheritedWidget {
  const _Permit({required this.enabled, required super.child});
  final bool enabled;
  @override
  bool updateShouldNotify(_Permit oldWidget) => enabled != oldWidget.enabled;
}
