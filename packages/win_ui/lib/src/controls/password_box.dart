part of 'input.dart';

/// 密码框。按住眼睛或 Alt+F8 仅临时显示字形，松开、移出、失焦或切换应用即遮蔽。
/// 输入法、读屏、复制和剪切仍按密码处理，不创建第二份文本或隐藏的明文编辑器。
class WinPasswordBox extends WinInput {
  const WinPasswordBox({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.onSubmitted,
    super.focusNode,
    super.autofocus,
    super.onFocus,
    super.onBlur,
    super.onKeyEvent,
    super.onAction,
    super.tapRegionGroupId,
    super.disabled,
    super.readOnly,
    super.maxLength,
    super.inputFormatters,
    super.obscuringCharacter,
    super.placeholder,
    super.placeholderStyle,
    super.caretStyle,
    super.style,
    super.error,
    super.prefix,
    this.allowReveal = true,
  }) : super(
         obscureText: true,
         inputConfiguration: const .new(
           obscureText: true,
           enableSuggestions: false,
           autocorrect: false,
           enableIMEPersonalizedLearning: false,
           inputAction: .done,
         ),
       );

  /// 为 false 时不显示查看按钮，也不响应查看快捷键。
  final bool allowReveal;

  @override
  InputState createState() => _PasswordState();
}

class _PasswordState extends _WinInputState {
  int? _pointer;
  bool _key = false;
  bool get _available => (field as WinPasswordBox).allowReveal && !disabled && !readOnly;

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
  void didUpdateWidget(covariant WinPasswordBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_available ||
        field.modelValue != oldWidget.modelValue ||
        field.value != oldWidget.value ||
        field.focusNode != oldWidget.focusNode) {
      _clearReveal();
    }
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

  @override
  Widget? get _suffix => _available ? _eye : null;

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
