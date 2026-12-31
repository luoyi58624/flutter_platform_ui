import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div, Text, TextPainter;
import 'package:core_widgets/base_widgets.dart' show Input, InputState;
import 'package:core_widgets/style.dart' show CaretStyle, Style;
import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';

/// 带只读提示符的单行命令输入。上、下键临时浏览历史，Esc 清空，回车提交后继续输入。
///
/// 控件只处理编辑和导航，不解释文本或执行系统命令。选区和剪贴板沿用 [InputState]；
/// 提示符不进入可编辑内容。窄窗口会把长路径独立放在上一行。
class WinCommandLine extends Input {
  const WinCommandLine({
    super.key,
    required this.prompt,
    required this.onCommand,
    this.complete,
    this.onInterrupt,
    this.historyLimit = 50,
    this.color,
    this.fontSize = 16,
    super.autofocus,
    super.focusNode,
    super.maxLength,
  }) : assert(historyLimit >= 0),
       assert(fontSize > 0 && fontSize < double.infinity);

  final String prompt;

  /// 送出完整的一行，包括用户主动提交的空行。相同的连续命令只占用一条历史记录。
  final ValueChanged<String> onCommand;

  /// 输入当前行，返回可直接替换的完整候选行。Tab 和 Shift+Tab 循环选择，绝不触发提交。
  final Iterable<String> Function(String line)? complete;

  /// 没有选区时按 Ctrl+C 回调；有选区时仍走普通复制。
  final ValueChanged<String>? onInterrupt;

  /// 设为 0 时清除并停止保留输入历史。历史不跨控件实例共享。
  final int historyLimit;
  final Color? color;
  final double fontSize;

  @override
  InputState createState() => _Line();
}

class _Line extends InputState {
  WinCommandLine get field => widget as WinCommandLine;
  final _commands = <String>[];
  int _offset = 0, _choice = -1;
  String _draft = '';
  String? _last;
  List<String> _choices = const [];
  Style? _line;
  CaretStyle? _caret;

  @override
  Style? get style => _line ?? super.style;
  @override
  CaretStyle get defaultCaretStyle => super.defaultCaretStyle.merge(_caret);

  @override
  void didUpdateWidget(Input oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_commands.length > field.historyLimit) {
      _commands.removeRange(0, _commands.length - field.historyLimit);
      _clearNavigation();
    }
  }

  void _clearNavigation() {
    _offset = 0;
    _choice = -1;
    _choices = const [];
    _draft = '';
    _last = null;
  }

  /// 写入候选时光标跟到末尾，不把每一次上下翻阅加入正文撤销栈。
  void _fill(String line) {
    replaceRange(0, text.length, line, selection: TextSelection.collapsed(offset: line.length), addToHistory: false);
    _last = text;
  }

  void _submit() {
    final command = text;
    if (command.trim().isNotEmpty && field.historyLimit > 0 && _commands.lastOrNull != command) {
      _commands.add(command);
      if (_commands.length > field.historyLimit) _commands.removeAt(0);
    }
    _clearNavigation();
    _fill('');
    field.onCommand(command);
  }

  void _recall(bool previous) {
    if (_last != text || _choice >= 0) _clearNavigation();
    if (_offset == 0) _draft = text;
    _offset = (_offset + (previous ? 1 : -1)).clamp(0, _commands.length);
    _fill(_offset == 0 ? _draft : _commands[_commands.length - _offset]);
  }

  void _complete(bool backwards) {
    if (_last != text || _offset > 0) _clearNavigation();
    if (_choices.isEmpty) {
      _choices = field.complete!(text)
          .where(
            (item) => !item.contains(RegExp(r'[\r\n]')) && (field.maxLength == null || item.length <= field.maxLength!),
          )
          .take(256)
          .toList();
      if (_choices.isEmpty) return;
      _choice = backwards ? 0 : -1;
    }
    _choice = (_choice + (backwards ? -1 : 1)) % _choices.length;
    _fill(_choices[_choice]);
  }

  @override
  KeyEventResult onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    final key = event.logicalKey;
    if (isComposing) return key == .tab ? .skipRemainingHandlers : .ignored;
    final keys = HardwareKeyboard.instance;
    if (keys.isMetaPressed || keys.isAltPressed) return .ignored;
    if (keys.isControlPressed) {
      if (key != .keyC || !selection.isCollapsed || field.onInterrupt == null) return .ignored;
      if (event is KeyDownEvent) {
        final line = text;
        _clearNavigation();
        _fill('');
        field.onInterrupt!(line);
      }
    } else if (key == .enter || key == .numpadEnter) {
      if (event is KeyDownEvent) _submit();
    } else if (key == .tab && field.complete != null) {
      _complete(keys.isShiftPressed);
    } else if ((key == .arrowUp || key == .arrowDown) && !keys.isShiftPressed) {
      _recall(key == .arrowUp);
    } else if (key == .escape && text.isNotEmpty) {
      _clearNavigation();
      _fill('');
    } else {
      return .ignored;
    }
    return .handled;
  }

  @override
  void didPerformAction(TextInputAction action) {
    super.didPerformAction(action);
    if (action == .done || action == .send || action == .go || action == .search) _submit();
  }

  @override
  Widget build(BuildContext context) {
    final color = field.color ?? ControlSkin.of(context).ink;
    final size = field.fontSize;
    final scaler = MediaQuery.textScalerOf(context);
    final font = Style(fontSize: size, color: color, lineHeight: 1.25);
    _line = font.copyWith(width: '100%', padding: EdgeInsets.zero);
    final labelStyle = Style.toTextStyle(font);
    _caret = CaretStyle(
      width: scaler.scale(size) * .48,
      height: 2,
      offset: Offset(0, scaler.scale(size) * .49),
      color: color,
      motionDuration: Duration.zero,
    );
    final editor = super.build(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, box) {
          final label = Text(field.prompt, style: font);
          final painter = TextPainter(
            text: TextSpan(text: field.prompt, style: Div.maybeOf(context)?.textStyle.merge(labelStyle) ?? labelStyle),
            textScaler: scaler,
            textDirection: TextDirection.ltr,
          )..layout();
          final separate = painter.width + math.min(box.maxWidth * .4, scaler.scale(size) * 10) > box.maxWidth;
          painter.dispose();
          if (separate) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [label, editor],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              label,
              Expanded(child: editor),
            ],
          );
        },
      ),
    );
  }
}
