part of 'index.dart';

/// Windows 常开式组合框（CBS_SIMPLE）。编辑框保留完整输入，列表跟随前缀定位，
/// 点击候选或按上下键用其 [SelectOption.value] 替换输入。列表永远可见，不创建弹层。
///
/// [value] 可为列表之外的文字，例如字号 13.5。[onChanged] 为 null 时禁用。
/// [onSubmitted] 仅在 Enter 或双击候选时调用。将控件放在有界高度内或指定 [height]。
class const WinSimpleComboBox({
  super.key,
  required final String value,
  required final List<SelectOption<String>> options,
  required final ValueChanged<String>? onChanged,
  final ValueChanged<String>? onSubmitted,
  final String? semanticLabel,
  final FocusNode? focusNode,
  final bool autofocus = false,
  final bool error = false,
  final double? height,

  /// 列表行高，不影响上方的输入框。实际行高不会小于文本所需高度。
  final double? rowHeight,
}) extends StatefulWidget {
  this
    : assert(height == null || height > 0 && height < double.infinity),
      assert(rowHeight == null || rowHeight > 0 && rowHeight < double.infinity);

  @override
  State<WinSimpleComboBox> createState() => _SimpleComboState();
}

class _SimpleComboState extends State<WinSimpleComboBox> {
  final _edit = GlobalKey<InputState>();
  FocusNode? _own;
  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());
  int _index = -1;

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _match();
  }

  @override
  void didUpdateWidget(WinSimpleComboBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value || widget.options != oldWidget.options) _match();
  }

  void _match() {
    final query = widget.value.toLowerCase();
    _index = -1;
    if (query.isEmpty) return;
    for (var i = 0; i < widget.options.length; i++) {
      final option = widget.options[i];
      if (option.disabled) continue;
      final value = option.value.toLowerCase();
      if (query == value) {
        _index = i;
        return;
      }
      if (_index < 0 && value.startsWith(query)) _index = i;
    }
  }

  void _select(String value) {
    if (widget.onChanged == null) return;
    if (value != widget.value) widget.onChanged!(value);
    _focus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final edit = _edit.currentState;
      if (edit != null && !edit.isComposing && widget.onChanged != null) edit.selectAll();
    });
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || widget.onChanged == null || _edit.currentState?.isComposing == true) return .ignored;
    final keys = HardwareKeyboard.instance;
    if (keys.isAltPressed || keys.isControlPressed || keys.isMetaPressed || keys.isShiftPressed) return .ignored;
    final key = event.logicalKey;
    if ((key == .enter || key == .numpadEnter) && widget.onSubmitted != null) {
      if (event is KeyDownEvent) widget.onSubmitted!(widget.value);
      return .handled;
    }
    if (key != .arrowUp && key != .arrowDown) return .ignored;
    final step = key == .arrowUp ? -1 : 1;
    final options = widget.options;
    final from = _index < 0 && step < 0 ? options.length : _index;
    for (var i = from + step; i >= 0 && i < options.length; i += step) {
      if (!options[i].disabled) {
        _select(options[i].value);
        break;
      }
    }
    return .handled;
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final dpi = MediaQuery.devicePixelRatioOf(context);
    final font = MediaQuery.textScalerOf(context).scale(skin.controlFontSize);
    final row =
        widget.rowHeight ??
        (skin.classic
            ? (font * 1.32 * dpi).round() / dpi + (dpi < 1.5 ? 3 / dpi : 0)
            : math.max(skin.controlHeight, font * 1.3 + 4));
    final input = skin.classic
        ? math.max(font * 1.3 + 3, ((font * 1.32 * dpi).round() + (dpi < 1.5 ? 8 : 7)) / dpi)
        : math.max(skin.controlHeight, font * 1.3 + 10);
    final disabled = widget.onChanged == null;
    return LayoutBuilder(
      builder: (context, box) {
        final height = box.constrainHeight(widget.height ?? input + row * 7 + 2 / dpi);
        return SizedBox(
          height: height,
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              Input(
                key: _edit,
                tapRegionGroupId: _edit,
                value: widget.value,
                onChanged: widget.onChanged,
                autofocus: widget.autofocus,
                focusNode: _focus,
                disabled: disabled,
                themeData: WinInputThemeData(error: widget.error),
                onKeyEvent: _key,
                style: .new(height: math.min(input, height), minHeight: 0, lineHeight: 1.3),
              ),
              Expanded(
                child: TapRegion(
                  groupId: _edit,
                  child: ExcludeFocus(
                    child: _ComboList(
                      rowHeight: row,
                      options: widget.options,
                      selected: {if (_index >= 0) widget.options[_index].value},
                      onChanged: disabled ? null : (values) => _select(values.single),
                      onActivate: widget.onSubmitted,
                      semanticLabel: widget.semanticLabel,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 列表只是编辑框的候选区域，不另占一个 Tab 位置；选中色和灰色轨道常驻。
class _ComboList extends WinListBox<String> {
  const _ComboList({
    required super.rowHeight,
    required super.options,
    required super.selected,
    required super.onChanged,
    required super.onActivate,
    required super.semanticLabel,
  });
}
