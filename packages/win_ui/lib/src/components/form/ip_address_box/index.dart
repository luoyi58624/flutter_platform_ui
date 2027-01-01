import 'dart:async';

import 'package:core_widgets/base_widgets.dart' show Input, InputState;
import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/services.dart';

import '../input_frame/index.dart';

/// 四段式 IPv4 地址编辑框。只负责本地文本输入，不读取或修改设备网络设置。
///
/// 完整地址可一次粘贴。空白地址为 ''，部分填写时以点保留段位，如 '10..0.'。
/// 每段为 0 至 255 的十进制数，三位后自动进入下一段。
class const WinIpAddressBox({
  super.key,
  required final String value,
  required final ValueChanged<String>? onChanged,
  final bool autofocus = false,
  final bool readOnly = false,
  final String semanticLabel = 'IP 地址',
  final Style? style,
}) extends StatefulWidget {
  static final _octet = RegExp(r'^[0-9]{1,3}$');

  static bool _valid(String part) => _octet.hasMatch(part) && int.parse(part) <= 255;

  /// 判断四段是否填写完整。输入中间状态不作为可用地址。
  static bool isComplete(String value) {
    final parts = value.split('.');
    return parts.length == 4 && parts.every(_valid);
  }

  @override
  State<WinIpAddressBox> createState() => _AddressState();
}

class _AddressState extends State<WinIpAddressBox> {
  final _fields = List.generate(4, (_) => GlobalKey<InputState>());
  final _focus = List.generate(4, (_) => FocusNode());
  final _model = List.generate(4, (_) => ValueNotifier(''));
  final _group = Object();
  late final _rules = List.generate(
    4,
    (i) => [TextInputFormatter.withFunction((before, after) => _format(i, before, after))],
  );

  bool get _enabled => widget.onChanged != null;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _sync(widget.value);
  }

  @override
  void didUpdateWidget(WinIpAddressBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) _sync(widget.value);
  }

  void _sync(String value) {
    final parts = value.split('.');
    if (parts.length > 4 || parts.any((v) => v.isNotEmpty && !WinIpAddressBox._valid(v))) {
      throw ArgumentError.value(value, 'value', '每段必须为空或 0 到 255 的十进制数');
    }
    // 模型赋值也会触发子框的 onChanged。外部同步和整串粘贴不能逐段发出中间值。
    _syncing = true;
    try {
      for (var i = 0; i < 4; i++) {
        _model[i].value = i < parts.length ? parts[i] : '';
      }
    } finally {
      _syncing = false;
    }
  }

  String get _address {
    final result = _model.map((field) => field.value).join('.');
    return result == '...' ? '' : result;
  }

  @override
  void dispose() {
    for (final n in _focus) {
      n.dispose();
    }
    for (final value in _model) {
      value.dispose();
    }
    super.dispose();
  }

  void _move(int index, {bool select = true}) {
    if (index < 0 || index >= 4 || !_enabled) return;
    _focus[index].requestFocus();
    final state = _fields[index].currentState;
    if (state == null) return;
    if (select) {
      state.selectAll();
    } else {
      state.setSelection(.collapsed(offset: state.text.length));
    }
  }

  /// 先验证整段粘贴，再在本次输入事务结束后统一提交；失败不修改任何一个段。
  TextEditingValue _format(int index, TextEditingValue before, TextEditingValue after) {
    final text = after.text;
    if (text.isEmpty || WinIpAddressBox._valid(text)) return after;
    if (!text.contains('.')) return before;
    final selection = before.selection;
    final inserted = text.length - before.text.length + selection.end - selection.start;
    final start = selection.isValid ? selection.start : 0;
    // 平台既可发整值替换，也可发送光标处的插入。只有两侧原文都未变化才剥掉前后缀，
    // 不能把超范围的“999.1.2.3”丢掉一位后误认成合法的“99.1.2.3”。
    final inPlace =
        selection.isValid &&
        inserted > 0 &&
        start + inserted <= text.length &&
        text.startsWith(before.text.substring(0, start)) &&
        text.endsWith(before.text.substring(selection.end));
    final paste = inPlace ? text.substring(start, start + inserted).trim() : text.trim();
    if (paste == '.' && before.text.isNotEmpty) {
      scheduleMicrotask(() {
        if (mounted && !widget.readOnly) _move(index + 1);
      });
    } else if (WinIpAddressBox.isComplete(paste)) {
      scheduleMicrotask(() {
        if (!mounted || !_enabled || widget.readOnly || _address == paste) return;
        _sync(paste);
        widget.onChanged!(paste);
        _move(3, select: false);
      });
    }
    return before;
  }

  void _edit(int index, String text) {
    if (_syncing) return;
    widget.onChanged?.call(_address);
    if (text.length == 3 && _focus[index].hasFocus) _move(index + 1);
  }

  KeyEventResult _key(int i, KeyEvent event) {
    if (event is! KeyDownEvent) return .ignored;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isAltPressed || keys.isMetaPressed || keys.isShiftPressed) return .ignored;
    final state = _fields[i].currentState!;
    if (state.isComposing) return .ignored;
    final sel = state.selection;
    final key = event.logicalKey;
    if (key == .period || key == .numpadDecimal) {
      if (state.text.isNotEmpty) _move(i + 1);
      return .handled;
    }
    if (!sel.isCollapsed) return .ignored;
    if (i > 0 && sel.start == 0 && (key == .arrowLeft || key == .backspace)) {
      _move(i - 1, select: false);
      return .handled;
    }
    if (i < 3 && sel.end == state.text.length && key == .arrowRight) {
      _move(i + 1);
      return .handled;
    }
    return .ignored;
  }

  @override
  Widget build(BuildContext context) {
    final frame = InputFrame(context, widget.style, error: false, readOnly: widget.readOnly);
    return Div(
      disabled: !_enabled,
      style: frame.frame,
      semantics: .new(label: widget.semanticLabel, container: true),
      child: Directionality(
        textDirection: .ltr,
        child: Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) const Text('.'),
              Expanded(
                child: Div(
                  semantics: .new(label: '第 ${i + 1} 段', container: true, mergeDescendants: true),
                  child: _Octet(
                    key: _fields[i],
                    focusNode: _focus[i],
                    modelValue: _model[i],
                    autofocus: widget.autofocus && i == 0,
                    tapRegionGroupId: _group,
                    disabled: !_enabled,
                    readOnly: widget.readOnly,
                    themeData: .new(caretStyle: frame.caret),
                    inputFormatters: _rules[i],
                    onKeyEvent: (_, event) => _key(i, event),
                    onChanged: (text) => _edit(i, text),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 地址的四段共用父级输入框。每段只需要编辑行为，不能叠加四份外框和清除按钮。
class const _Octet({
  super.key,
  super.focusNode,
  super.modelValue,
  super.autofocus,
  super.tapRegionGroupId,
  super.disabled,
  super.readOnly,
  super.themeData,
  super.inputFormatters,
  super.onKeyEvent,
  super.onChanged,
}) extends Input {
  this
    : super(
        style: const .new(textAlign: .center, width: '100%'),
        inputConfiguration: const .new(inputType: .number, inputAction: .next),
      );

  @override
  InputState createState() => InputState();
}
