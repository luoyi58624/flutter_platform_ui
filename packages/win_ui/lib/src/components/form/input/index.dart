import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Button, FormItem, Input, InputState, InputThemeData, Tokens;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/services.dart';

import '../input_frame/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

part 'theme.dart';

/// 只替换输入框外观和附件，不重建选区与输入法。
class WinInputState extends InputState {
  WinInputThemeData _input = const .new();
  Widget? get _suffix => _input.suffix ?? (_available ? _eye : null);
  bool get _clearable => _input.clearable == true;
  InputFrame? _frame;
  double _width = 0;
  (ControlSkin, Color, double, Object)? _clearAppearance;
  Widget? _clearAction;

  @override
  Style? get style => _frame?.frame ?? super.style;

  @override
  CaretStyle get defaultCaretStyle => super.defaultCaretStyle.merge(_frame?.caret);

  @override
  Style? get placeholderStyle => Style(color: _frame?.hint).merge(super.placeholderStyle);

  @override
  Widget build(BuildContext context) {
    _input = const WinInputThemeData()
        .merge(StyleContext(context).getVar<InputThemeData>(Tokens.input))
        .merge(widget.themeData);
    if (!_available) _clearReveal();
    _frame = .new(
      context,
      _input.style?.merge(widget.style) ?? widget.style,
      error: _input.error == true || (FormItem.maybeOf(context)?.error ?? formError)?.isNotEmpty == true,
      readOnly: readOnly,
      singleLine: widget.singleLine,
      fixed: widget.minLine == widget.maxLine ? widget.minLine : null,
    );
    if (!_clearable || disabled || readOnly) {
      _clearAction = null;
      _clearAppearance = null;
    }
    if (!_clearable && _input.prefix == null && _suffix == null) return buildWithTheme(context, _input);
    return LayoutBuilder(
      builder: (context, constraints) {
        _width = _frame!.width(constraints);
        return buildWithTheme(context, _input);
      },
    );
  }

  @override
  Widget buildContent(BuildContext context, Widget editable) {
    final suffix = _suffix;
    if (!_clearable && _input.prefix == null && suffix == null) return editable;
    // 给正文保留一个字、插入点和内边距。窄窗先收紧附属间距，清除键仍保留独立命中区。
    final free = _width - math.min(56.0, _width * .55);
    final slots = (_input.prefix == null ? 0 : 1) + (suffix == null ? 0 : 1);
    Widget content(Widget editor, bool clear) {
      final action = clear ? math.min(22.0, free) : 0.0;
      final limit = (free - action) / math.max(slots, 1);
      final edge = math.min(ControlSkin.prefixPadding.start, limit / 5);
      final gap = math.min(ControlSkin.prefixPadding.end, limit / 12);
      Widget slot(Widget child, bool prefix) => Div(
        style: .new(maxWidth: limit),
        child: Padding(
          padding: EdgeInsetsDirectional.only(start: prefix ? edge : gap, end: prefix ? gap : edge),
          child: child,
        ),
      );
      return Row(
        crossAxisAlignment: widget.singleLine ? .center : .start,
        children: [
          if (_input.prefix case final prefix?) slot(prefix, true),
          Expanded(child: editor),
          if (clear)
            Padding(
              padding: .only(top: _frame!.clearTop),
              child: _clearButton(context, action),
            ),
          if (suffix != null) slot(suffix, false),
        ],
      );
    }

    if (!_clearable || readOnly || disabled) return content(editable, false);
    // 光标、拖选与组字都会触发通知，但只有空与非空的切换改变布局。
    // 直接读缓冲区长度，不为清除按钮组装 TextEditingValue 或拼接全文。
    // 两种行只在这次 buildContent 有效，正文、前后缀或宽度变化后由下一轮重新构建。
    Widget? empty, filled;
    return ListenableBuilder(
      listenable: editingValue,
      child: editable,
      builder: (context, editor) =>
          buffer.length == 0 ? (empty ??= content(editor!, false)) : (filled ??= content(editor!, true)),
    );
  }

  /// 清除动作保留键盘连接，不向正文再次派发点击。
  Widget _clearButton(BuildContext context, double width) {
    final skin = ControlSkin.of(context);
    final color = _frame?.frame.color ?? skin.ink;
    final appearance = (skin, color, width, tapRegionGroup);
    if (_clearAppearance == appearance) return _clearAction!;
    _clearAppearance = appearance;
    final activation = Button.wrapEvent(
      onTap: (e) {
        e.stopPropagation();
        if (!mounted || disabled || readOnly || !_clearable || buffer.length == 0) return;
        clear();
        requestEditorFocus();
      },
    );
    return _clearAction = TapRegion(
      groupId: tapRegionGroup,
      child: StopPropagation(
        child: Div(
          event: activation,
          semantics: Button.wrapSemantics(label: '清除', onTap: activation?.onTap),
          style: .new(
            width: width,
            height: 22,
            iconSize: 14,
            alignment: .center,
            cursor: SystemMouseCursors.click,
            onHover: .new(bgColor: skin.accent.withValues(alpha: .15)),
            onTap: .new(bgColor: skin.accent.withValues(alpha: .25)),
            onFocusVisible: skin.focus,
          ),
          child: WinIcon(.close, size: 13, color: color),
        ),
      ),
    );
  }

  // 只改变密码字形，输入法、读屏、复制和剪切始终使用同一份遮蔽文档。
  int? _pointer;
  bool _key = false;
  bool get _available => widget.obscureText && _input.allowReveal == true && !disabled && !readOnly;

  @override
  bool get revealObscuredText => _available && (_pointer != null || _key);

  void _clearReveal() {
    _pointer = null;
    _key = false;
  }

  void _hide() {
    if (_pointer != null || _key) setState(_clearReveal);
  }

  @override
  void didChangeValue(String previous) {
    // 同一个 modelValue 也可能收到另一份内容，不能让按住查看跨越这次更新。
    _clearReveal();
    super.didChangeValue(previous);
  }

  // 即使新旧正文相同，重置表单或换字段也会换文档。先结束查看，再让输入法接入新文档。
  @override
  void replaceDocument(EditableDocument document) {
    _clearReveal();
    super.replaceDocument(document);
  }

  @override
  void didUpdateWidget(Input oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.modelValue != oldWidget.modelValue || widget.focusNode != oldWidget.focusNode) _clearReveal();
  }

  @override
  void deactivate() {
    _clearReveal();
    super.deactivate();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != .resumed) _hide();
    super.didChangeAppLifecycleState(state);
  }

  @override
  void onBlur(EventDetails details) {
    _hide();
    super.onBlur(details);
  }

  @override
  KeyEventResult onKeyEvent(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (_key && event is KeyUpEvent && (key == .f8 || key == .altLeft || key == .altRight)) {
      _hide();
      return .handled;
    }
    if (_available &&
        key == .f8 &&
        event is KeyDownEvent &&
        HardwareKeyboard.instance.isAltPressed &&
        !event.synthesized &&
        _pointer == null &&
        buffer.length > 0) {
      setState(() => _key = true);
      return .handled;
    }
    if (event is KeyDownEvent) _hide();
    return super.onKeyEvent(node, event);
  }

  /// 只有按下时的指针能结束此次查看，不给附属按钮额外的 Tab 焦点。
  late final Widget _eye = StopPropagation(
    child: Div(
      semantics: .new(label: '按住查看密码，或按住 Alt+F8'),
      style: const .new(
        width: 24,
        height: 22,
        alignment: .center,
        cursor: SystemMouseCursors.basic,
        onHover: .new(bgColor: .new(0x200078d4)),
        onTap: .new(bgColor: .new(0x400078d4)),
      ),
      event: .new(
        behavior: .opaque,
        onPointerDown: (e) {
          if (!_available || e.buttons != kPrimaryButton || revealObscuredText || buffer.length == 0) return;
          requestEditorFocus();
          setState(() => _pointer = e.pointer);
        },
        onPointerUp: (e) {
          if (e.pointer == _pointer) _hide();
        },
        onPointerCancel: (e) {
          if (e.pointer == _pointer) _hide();
        },
        onPointerExit: (_) {
          if (_pointer != null) _hide();
        },
      ),
      child: const WinIcon(.eye, size: 15),
    ),
  );
}
