import 'package:core_widgets/base_widgets.dart' show PopupMenu;
import 'package:core_widgets/cores.dart' show Div, MenuItem, PopupPlacement, PopupState;
import 'package:core_widgets/style.dart' show Style;
import 'package:core_widgets/flutter_widgets.dart';

import '../command/index.dart';
import '../symbol/index.dart';

/// 单一焦点的下拉命令。鼠标、Enter、空格均由基础按钮处理，弹层沿用 [PopupMenu]。
/// [getItems] 适合依赖当前选区的菜单，优先于静态 [items]。
class const WinMenuButton({
  super.key,
  required final Widget child,
  final List<MenuItem> items = const [],
  final List<MenuItem> Function()? getItems,
  final bool disabled = false,
  final String? tooltip,
  final String? semanticLabel,
  final PopupPlacement? placement,
  final bool chevron = false,
  final double? width,
  final double? height,
  final Style? style,
}) extends StatefulWidget {
  @override
  State<WinMenuButton> createState() => _WinMenuButtonState();
}

class _WinMenuButtonState extends State<WinMenuButton> {
  final _popup = GlobalKey<PopupState>();
  bool _open = false;
  bool get _enabled => !widget.disabled && (widget.items.isNotEmpty || widget.getItems != null);

  @override
  Widget build(BuildContext context) => PopupMenu(
    popupKey: _popup,
    placement: widget.placement,
    triggers: const {},
    menus: _enabled ? widget.items : const [],
    getMenus: _enabled ? widget.getItems : null,
    onOpenChanged: (value) {
      if (mounted && _open != value) setState(() => _open = value);
    },
    child: Div(
      semantics: .new(expanded: _open),
      child: WinCommandButton(
        width: widget.width,
        height: widget.height,
        selected: _open,
        style: widget.style,
        tooltip: widget.tooltip,
        semanticLabel: widget.semanticLabel,
        onPressed: _enabled ? () => _popup.currentState?.toggle() : null,
        child: widget.chevron
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: widget.child),
                  const SizedBox(width: 6),
                  const WinIcon(.down, size: 10),
                ],
              )
            : widget.child,
      ),
    ),
  );
}
