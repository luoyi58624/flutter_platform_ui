import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Input, InputState;
import 'package:core_widgets/cores.dart' show EditableDocument, EditableEdit, EditableSpanBuilder;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/painting.dart' as painting show TextStyle;
import 'package:flutter/services.dart';

import '../components.dart';
import 'scroll_frame.dart';
import 'skin.dart';
import 'text_format.dart';

part 'rich_edit.dart';

/// 无边框文档编辑区。放在有确定高度的客户区内，正文、选区、输入法与历史始终属于同一编辑状态。
///
/// [wordWrap] 关闭时长行可以水平滚动，切换时不重置编辑历史。传入 `GlobalKey<InputState>`
/// 即可将选区、撤销、剪贴板等操作接到应用自己的菜单。普通表单请使用 WinInput。
class WinTextEditor extends Input {
  const WinTextEditor({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    super.style,
    super.caretStyle,
    super.autofocus,
    super.focusNode,
    super.readOnly,
    super.disabled,
    super.scrollController,
    super.onFocus,
    super.onBlur,
    super.onKeyEvent,
    super.inputFormatters,
    super.inputConfiguration,
    super.maxLength,
    super.tapRegionGroupId,
    super.placeholder,
    this.wordWrap = false,
    this.fixedScrollbars = true,
  }) : super.textarea(rows: 1);

  /// 按客户区宽度自动折行，不向原文插入换行符。
  final bool wordWrap;

  /// 短文档也显示禁用的滚动轨道，使输入时正文宽度稳定。
  final bool fixedScrollbars;

  @override
  InputState createState() => _DocumentState();
}

class _DocumentState extends InputState {
  WinTextEditor get field => widget as WinTextEditor;
  String get _defaultFamily => 'Consolas';
  Style? _paper;
  CaretStyle? _caret;

  @override
  bool get softWrap => field.wordWrap;
  @override
  bool get scrollbars => false;
  @override
  bool get retainSelectionOnBlur => true;
  @override
  Style? get style => _paper ?? super.style;
  @override
  CaretStyle get defaultCaretStyle => super.defaultCaretStyle.merge(_caret);

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    _caret = WinComponents.of(context).caretStyle;
    _paper = Style(
      fontFamily: _defaultFamily,
      fontSize: 16,
      lineHeight: 1.25,
      color: skin.ink,
      bgColor: skin.paper,
      padding: const .symmetric(horizontal: 2),
    ).merge(field.style);
    final line =
        (MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling).scale(_paper!.fontSize ?? 16) *
        (_paper!.lineHeight ?? 1.25);
    return WinScrollFrame(
      verticalStep: line,
      fixedTracks: !field.fixedScrollbars
          ? const {}
          : field.wordWrap
          ? const {Axis.vertical}
          : const {Axis.vertical, Axis.horizontal},
      child: super.build(context),
    );
  }
}
