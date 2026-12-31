import 'package:core_widgets/cores.dart' show Div, KeyEventDetails, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show Shortcut;
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/services.dart';

import '../input_frame/index.dart';

/// 快捷键编辑框。仅在当前框持焦时接收组合，返回快捷键声明，不注册全局命令。
/// Tab / Shift+Tab 仍用于遍历。Backspace 清除，Esc 放弃未完成的组合。
class const WinHotKeyBox({
  super.key,
  required final Shortcut? value,
  required final ValueChanged<Shortcut?>? onChanged,
  final String semanticLabel = '快捷键',
  final String placeholder = '无',
  final FocusNode? focusNode,
  final bool autofocus = false,

  /// 仿照桌面快捷方式，单独输入字母或数字时自动补上 Ctrl+Alt。
  final bool completeModifiers = true,
  final Style? style,
}) extends StatefulWidget {
  @override
  State<WinHotKeyBox> createState() => _HotKeyState();
}

class _HotKeyState extends State<WinHotKeyBox> {
  FocusNode? _owned;
  FocusNode get _focus => widget.focusNode ?? (_owned ??= FocusNode());
  String _pending = '';
  bool _captured = false;
  static final _modifiers = <LogicalKeyboardKey>{
    .shift,
    .shiftLeft,
    .shiftRight,
    .control,
    .controlLeft,
    .controlRight,
    .alt,
    .altLeft,
    .altRight,
    .meta,
    .metaLeft,
    .metaRight,
  };

  @override
  void dispose() {
    _owned?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(WinHotKeyBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onChanged == null || widget.focusNode != oldWidget.focusNode) {
      _pending = '';
      _captured = false;
    }
  }

  void _preview(String label) {
    if (_pending != label) setState(() => _pending = label);
  }

  void _key(KeyEventDetails details) {
    final event = details.originalEvent;
    if (widget.onChanged == null || !_focus.hasPrimaryFocus) return;
    final keys = HardwareKeyboard.instance;
    final key = event.logicalKey;
    final ctrl = keys.isControlPressed, alt = keys.isAltPressed;
    final shift = keys.isShiftPressed, meta = keys.isMetaPressed;
    if (key == .tab || (alt && key == .f4)) return;
    if (_modifiers.contains(key)) {
      if (!ctrl && !shift && !alt && !meta) _captured = false;
      final parts = [if (ctrl) 'Ctrl', if (alt) 'Alt', if (shift) 'Shift', if (meta) 'Win'];
      _preview(_captured || parts.isEmpty ? '' : '${parts.join('+')}+');
    } else if (event is KeyDownEvent && !event.synthesized) {
      _captured = ctrl || alt || shift || meta;
      _preview('');
      if (key == .escape || key == .backspace && !_captured || key == .delete && !_captured) {
        if (key != .escape && widget.value != null) widget.onChanged!(null);
      } else if (key.keyLabel.isNotEmpty) {
        final auto =
            widget.completeModifiers &&
            !ctrl &&
            !alt &&
            !meta &&
            key.keyLabel.length == 1 &&
            _letters.hasMatch(key.keyLabel);
        final next = Shortcut(key, control: ctrl || auto, alt: alt || auto, shift: shift, meta: meta);
        if (next.label != widget.value?.label) widget.onChanged!(next);
      }
    }
    // 已经由编辑框接收的组合不再触发所在窗口的同名快捷键。
    details.preventDefault();
    details.stopPropagation();
  }

  static final _letters = RegExp('[a-zA-Z0-9]');

  @override
  Widget build(BuildContext context) {
    final frame = InputFrame(context, widget.style, error: false);
    final value = _pending.isNotEmpty ? _pending : widget.value?.label ?? widget.placeholder;
    final enabled = widget.onChanged != null;
    return Div(
      focusNode: _focus,
      autofocus: widget.autofocus,
      disabled: !enabled,
      style: frame.frame.merge(const .new(alignment: .centerLeft, cursor: SystemMouseCursors.text, userSelect: .none)),
      semantics: .new(
        label: widget.semanticLabel,
        value: value,
        enabled: enabled,
        container: true,
        onTap: enabled ? _focus.requestFocus : null,
      ),
      event: .new(
        onTap: (_) => _focus.requestFocus(),
        onBlur: (_) {
          _captured = false;
          _preview('');
        },
        onKeyDown: _key,
        onKeyUp: _key,
        onKeyRepeat: _key,
      ),
      child: ExcludeSemantics(
        child: Text(value, style: const .new(maxLines: 1, textOverflow: .ellipsis)),
      ),
    );
  }
}
