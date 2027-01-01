import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart'
    show Button, FormItem, Input, InputState, InputThemeData, Tokens, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../skin/glass.dart';
import '../../skin/index.dart';

part 'ios18.dart';
part 'ios26.dart';

part 'theme.dart';

/// 带放大镜、清除按钮和搜索键的单行输入框。
///
/// onChanged 适合实时筛选；onSubmitted 在用户确认搜索时收到完整文本。
class IosSearchTextField extends Input {
  /// 默认不自动纠错，提交动作为搜索。自定义 inputConfiguration 时以传入配置为准。
  const IosSearchTextField({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.onSubmitted,
    super.onClear,
    super.placeholder = '搜索',
    super.placeholderStyle,
    super.focusNode,
    super.autofocus,
    super.readOnly,
    super.disabled,
    super.inputConfiguration = const .new(inputAction: .search, autocorrect: false),
    super.inputFormatters,
    super.maxLength,
    super.onFocus,
    super.onBlur,
    super.onAction,
    super.style,
    super.caretStyle,
    super.themeData,
  });
}

typedef _FieldSkin = ({
  double minHeight,
  double inset,
  double radius,
  Color fill,
  Border? edge,
  Filter? filter,
  List<BoxShadow>? shadow,
});

/// 只组合正文外观和附件。始终挂载同一个编辑器，不在输入、清空或切换版本时复制文本。
class IosInputState extends InputState with GlassSurface {
  static const _searchIcon = Icon.svg(
    '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round">'
    '<circle cx="8.3" cy="8.3" r="6.1"/><path d="m13 13 5 5"/></svg>',
  );
  late IosInputThemeData _input;
  bool get _search => widget is IosSearchTextField;
  Object? get _prefix => _input.prefix ?? (_search ? _searchIcon : null);
  bool get _clearable => _input.clearable ?? _search;
  bool get _showClear => _clearable && !disabled && !readOnly && focused && buffer.length > 0;
  bool get _hasSlots => _clearable || _prefix != null || _input.suffix != null;
  double _width = 0;

  @override
  bool get needsLens =>
      _search && !disabled && widget.style?.backdropFilter == null && widget.style?.borderRadius == null;

  /// 附件已经提供外侧留白，避免正文再消耗一次边距。
  @override
  EdgeInsets resolveContentPadding(EdgeInsets padding) {
    final rtl = Directionality.of(context) == .rtl;
    final start = _prefix != null;
    final end = _input.suffix != null || _showClear;
    return padding.copyWith(left: (rtl ? end : start) ? 0 : null, right: (rtl ? start : end) ? 0 : null);
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final vars = Div.of(context);
    _input = const IosInputThemeData().merge(vars.getVar<InputThemeData>(Tokens.input)).merge(widget.themeData);
    final local = _input.style?.merge(widget.style) ?? widget.style;
    final contrast = MediaQuery.highContrastOf(context);
    final material = skin.liquid ? _ios26(vars, search: _search, contrast: contrast) : _ios18(vars, search: _search);
    final ink = vars.textColor;
    final secondary = ink.withValues(alpha: contrast ? .8 : .5);
    final line = MediaQuery.textScalerOf(context).scale(local?.fontSize ?? 17) * (local?.lineHeight ?? 1.3);
    final height = math.max(material.minHeight, line + 12);
    final inline = FormItem.maybeOf(context) != null;
    final frame = Style(
      width: '100%',
      minHeight: height,
      height: widget.singleLine ? height : null,
      heightFactor: widget.singleLine ? 1 : null,
      alignment: widget.singleLine ? AlignmentDirectional.centerStart : null,
      padding: inline ? .zero : .symmetric(horizontal: material.inset, vertical: widget.singleLine ? 0 : 9),
      fontSize: 17,
      lineHeight: 1.3,
      iconSize: 18,
      iconColor: secondary,
      color: ink,
      borderRadius: .circular(material.radius),
      bgColor: inline ? const .new(0x00000000) : material.fill,
      border: inline
          ? null
          : contrast
          ? .all(borderColor: ink.withValues(alpha: .65), borderWidth: 1)
          : material.edge,
      backdropFilter: inline ? null : material.filter,
      boxShadow: inline ? null : material.shadow,
      onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: 2)),
      onDisabled: const .new(opacity: .45, cursor: SystemMouseCursors.basic),
    ).merge(local);
    final appearance = InputThemeData(
      style: frame,
      placeholderStyle: Style(color: secondary).merge(_input.placeholderStyle),
      caretStyle: CaretStyle(color: vars.primary).merge(_input.caretStyle),
    );
    if (!_hasSlots) return buildWithTheme(context, appearance);
    // 先测量外框。若把 LayoutBuilder 放进编辑根，首帧根和正文会重复消费 padding。
    return LayoutBuilder(
      builder: (context, constraints) {
        final box = constraints.deflate(frame.margin?.resolve(Directionality.of(context)) ?? EdgeInsets.zero);
        final width = Style.resolveLength(frame.width, box.maxWidth) ?? box.maxWidth;
        final maxWidth = Style.resolveLength(frame.maxWidth, box.maxWidth) ?? box.maxWidth;
        _width = box.constrainWidth(math.min(width, maxWidth));
        return buildWithTheme(context, appearance);
      },
    );
  }

  @override
  Widget buildContent(BuildContext context, Widget editable) {
    if (!_hasSlots) return editable;
    if (!_clearable) return _row(editable);
    return ValueListenableBuilder(
      valueListenable: editingValue,
      child: editable,
      builder: (context, _, editor) => _row(editor!),
    );
  }

  /// 附件总宽度不超过扣除清除按钮后的一半，给窄屏上的正文和光标留出空间。
  Widget _row(Widget editor) {
    final count = (_prefix != null ? 1 : 0) + (_input.suffix != null ? 1 : 0);
    final clear = _showClear;
    final width = math.min(40.0, _width / 3);
    final available = _width - (clear ? width : 0);
    Widget slot(Object child) => Div(
      style: .new(
        maxWidth: available / (2 * count),
        padding: const .symmetric(horizontal: 9),
        maxLines: 1,
        textOverflow: .ellipsis,
      ),
      child: child,
    );
    return Row(
      children: [
        if (_prefix case final prefix?) slot(prefix),
        Expanded(child: editor),
        if (_input.suffix case final suffix?) slot(suffix),
        if (clear) _clearButton(width),
      ],
    );
  }

  /// 与正文共用点击区域，拦截冒泡，避免清除后正文再次按点击位置定位。
  Widget _clearButton(double width) {
    final activation = Button.wrapEvent(
      onTap: (_) {
        clear();
        requestEditorFocus();
      },
    );
    return TapRegion(
      groupId: tapRegionGroup,
      child: Div(
        event: Event(onTapDown: (event) => event.stopPropagation(), onTap: (event) => event.stopPropagation()),
        child: Div(
          event: activation,
          semantics: Button.wrapSemantics(label: _input.clearButtonLabel ?? '清除', onTap: activation?.onTap),
          style: .new(
            alignment: .center,
            width: width,
            height: 36,
            iconSize: 18,
            iconColor: style?.iconColor,
            cursor: SystemMouseCursors.click,
            onTap: const .new(opacity: .55),
          ),
          child: const Icon.svg(
            '<svg viewBox="0 0 20 20" fill="currentColor"><path fill-rule="evenodd" '
            'd="M10 1a9 9 0 1 0 0 18 9 9 0 1 0 0-18ZM6 7.2 7.2 6 10 8.8 12.8 6 14 7.2 11.2 10 '
            '14 12.8 12.8 14 10 11.2 7.2 14 6 12.8 8.8 10Z"/></svg>',
          ),
        ),
      ),
    );
  }
}
