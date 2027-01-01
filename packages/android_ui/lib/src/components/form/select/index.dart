import 'dart:math' as math;

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show SelectOptionState, SelectState, Input;
import 'package:flutter/services.dart' show TextInputConfiguration;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/row_ink.dart';
import '../../basic/icon/index.dart';
import '../../data/menu/index.dart';
import '../../data/menu_item/index.dart';
import '../input/index.dart';

/// Material 下拉选择。高度跟随输入框，大字号按正文增高；业务值、搜索、键盘、虚拟列表和表单由基础 Select 统一管理。
class AndroidSelectState<T extends Object> extends SelectState<T> {
  @override
  String get clearLabel => widget.clearLabel ?? '清除选择';

  @override
  PopupTransition get transition => super.transition ?? const _SelectTransition();

  @override
  Widget buildDefaultTrigger(BuildContext context) {
    final vars = Div.of(context);
    final local = vars.getStyle(Tokens.select, widget.style);
    final input = InputAppearance.of(context, local?.vars?[Tokens.input] as InputThemeData?);
    final compact = input.compact ?? false;
    final inputPadding = input.style?.padding;
    final fieldStyle = Style(
      direction: Directionality.of(context),
      alignment: AlignmentDirectional.centerStart,
      minWidth: 120,
      // 尾部热区本身已包住图标，两种选择器无需再在箭头外添加输入框默认留白。
      padding:
          inputPadding ??
          EdgeInsetsDirectional.only(
            start: compact
                ? 8
                : context.useM3
                ? 16
                : 12,
          ),
    ).merge(local);
    final invalid = input.error == true || InputAppearance.hasError(context, validationError);
    if (widget.searchable) {
      Widget editor(String? hint) => ListenableBuilder(
        listenable: triggerFocusNode,
        builder: (context, _) => Input(
          key: searchInputKey,
          inlineRules: isOpen || triggerFocusNode.hasFocus || value == null ? null : _summary,
          modelValue: queryModel,
          focusNode: triggerFocusNode,
          autofocus: widget.autofocus,
          readOnly: widget.readOnly,
          disabled: widget.disabled,
          placeholder: hint,
          themeData: input.merge(
            AndroidInputThemeData(
              error: invalid,
              suffix: LayoutBuilder(builder: (context, constraints) => _actions(constraints.maxWidth, compact)),
            ),
          ),
          style: fieldStyle,
          inputConfiguration: TextInputConfiguration(inputAction: .search),
          onPressed: (_) => open(),
          onChanged: setQuery,
          onKeyEvent: handleKey,
          onSubmitted: (_) => chooseActive(),
        ),
      );
      final showSelection = isOpen && (!widget.multiple || query.isEmpty) && value != null;
      final hint = showSelection ? displayText : widget.placeholder;
      if (!widget.multiple) return editor(hint);
      // 保持编辑根稳定。只在打开且无检索草稿时按当帧约束计算占位摘要，不监听滚动或修改输入值。
      return LayoutBuilder(
        builder: (context, constraints) =>
            editor(showSelection ? _searchHint(context, constraints, fieldStyle, input, compact, hint) : hint),
      );
    }
    final appearance = input.resolve(context, style: fieldStyle, error: invalid, disabled: widget.disabled);
    final text = displayText;
    return buildTriggerBox(
      style: appearance.style!,
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Expanded(
              child: ExcludeSemantics(
                child: text.length >= 3
                    ? _summaryLine(text)
                    : Div(
                        style: Style(
                          maxLines: 1,
                          textOverflow: .ellipsis,
                        ).merge(value == null ? appearance.placeholderStyle : null),
                        child: text.isEmpty ? widget.placeholder : text,
                      ),
              ),
            ),
            _actions(constraints.maxWidth, appearance.compact!),
          ],
        ),
      ),
    );
  }

  /// 同一份尺寸同时用于搜索操作和正文宽度预算，防止展开时尾部数量被二次省略。
  static double _searchActionWidth(double available, bool clear, bool compact) {
    final width = InputAppearance.actionWidth(available, count: clear ? 2 : 1, compact: compact, reserve: 0);
    return clear ? math.min(width, 40) : width;
  }

  /// 搜索框已为编辑器留出空间；普通触发器则在扣除留白后按整行宽度分配操作区。
  Widget _actions(double available, bool compact) {
    final icons = Components.instance.icons;
    final custom = widget.icons;
    final showClear = canClear;
    final arrow = custom != null
        ? (isOpen ? custom.collapse : custom.expand)
        : identical(icons, const AndroidPlatformIcons())
        ? (isOpen ? Icons.arrow_drop_up : Icons.arrow_drop_down)
        : (isOpen ? icons.collapse : icons.expand);
    final width = widget.searchable
        ? _searchActionWidth(available, showClear, compact)
        : InputAppearance.actionWidth(available, count: showClear ? 2 : 1, compact: compact);
    Style action(double size) => .new(width: size, height: size, iconSize: compact ? 20 : 24);
    return Row(
      mainAxisSize: .min,
      children: [
        if (showClear)
          StopPropagation(
            child: IconButton(
              icon: custom?.close ?? icons.close,
              tooltip: clearLabel,
              style: action(math.min(width, 40)),
              onTap: (event) {
                event.stopPropagation();
                clear();
              },
            ),
          ),
        if (widget.searchable)
          IconButton(
            key: const ValueKey('select-toggle'),
            style: action(width),
            icon: arrow,
            tooltip: isOpen ? '收起选项' : '展开选项',
            disabled: !enabled,
            onTap: (event) {
              event.stopPropagation();
              toggle();
            },
          )
        else
          ExcludeSemantics(
            child: Div(
              style: .new(width: width, alignment: .center),
              child: arrow,
            ),
          ),
      ],
    );
  }

  @override
  Widget buildPanel(BuildContext context, Widget child) {
    // 在选色前就带入局部面板底色。选择器按触发器定宽，不继承命令菜单的宽度下限。
    final style =
        AndroidMenuState.styleFor(
          context,
          (Div.of(context).getVar<MenuStyle>(Tokens.menu) ?? const .new()).merge(.new(style: widget.panelStyle)),
        ).style!.copyWith(
          width: widget.panelStyle?.width,
          minWidth: widget.panelStyle?.minWidth,
          maxWidth: widget.panelStyle?.maxWidth,
        );
    // 不改业务指定的内边距。横屏软键盘上方只够展示一项时，优先留给选项本身。
    if (widget.panelStyle?.padding != null || style.padding != const EdgeInsets.symmetric(vertical: 8)) {
      return Div(style: style, child: child);
    }
    final extent = resolveOptionExtent(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = ((constraints.maxHeight - extent) / 2).clamp(0.0, 8.0);
        return Div(
          style: inset == 8 ? style : style.copyWith(padding: EdgeInsets.symmetric(vertical: inset)),
          child: child,
        );
      },
    );
  }

  @override
  Style buildOptionStyle(BuildContext context, SelectOptionState<T> option) {
    final item = MenuItem(
      title: option.option.label,
      selected: option.selected,
      disabled: option.disabled,
      style: widget.optionStyle,
    );
    final base = AndroidMenuInk.itemStyle(context, item);
    // 选项本身不接收键盘焦点，使用菜单已校正过的同一层焦点色。
    final active = option.active ? base.onFocusVisible?.bgColor : null;
    return base.copyWith(onSelected: null, bgColor: active ?? base.bgColor).merge(widget.optionStyle);
  }

  @override
  Widget decorateOption(BuildContext context, SelectOptionState<T> option, Div row) => AndroidRowInk.ripple(row);

  /// 仅搜索器自身的操作有确定尺寸；自定义触发器、用户的前后缀不经过此路径。
  String _searchHint(
    BuildContext context,
    BoxConstraints constraints,
    Style style,
    AndroidInputThemeData theme,
    bool compact,
    String text,
  ) {
    final appearance = theme.resolve(context, style: style);
    final direction = Directionality.of(context);
    final width = appearance.availableWidth(constraints, direction);
    final padding = appearance.style!.padding!.resolve(direction);
    final (start, end) = direction == .rtl ? (padding.right, padding.left) : (padding.left, padding.right);
    final slot = width - InputAppearance.contentReserve(width);
    final (:edge, :gap) = InputAppearance.slotInsets(slot, end);
    final showClear = canClear;
    final button = _searchActionWidth(slot - edge - gap, showClear, compact);
    final budget = width - start - edge - gap - (showClear ? 2 : 1) * button - (appearance.caretStyle!.width ?? 1.5);
    return selectedCaption(context, text, budget, field: appearance.style!);
  }

  /// 仅在编辑器静止时投影，保留原文、选区和读屏；获焦、组字和键盘选择始终使用原始文本。
  late final _summary = {
    RegExp(r'.+'): (BuildContext context, RegExpMatch match) => ExcludeSemantics(child: _summaryLine(match[0]!)),
  };

  /// 普通与可搜索触发器按各自正文槽的实际宽度投影，不能用含两端按钮的外框估算。
  Widget _summaryLine(String text) => LayoutBuilder(
    builder: (context, constraints) {
      final font = Div.of(context).textStyle.fontSize ?? 16;
      final scaled = MediaQuery.textScalerOf(context).scale(font);
      final caption = selectedCaption(context, text, constraints.maxWidth);
      // 只剩一个字宽时，原生单行省略可能连首字都无法绘制；缩放最短摘要，不裁开组合字。
      if (constraints.maxWidth < 2 * scaled) {
        final first = text.characters.first;
        final minimal = first == text ? first : '$first…';
        return FittedBox(
          fit: .scaleDown,
          child: Div(child: caption == text ? minimal : caption),
        );
      }
      return Div(
        style: const .new(maxLines: 1, textOverflow: .ellipsis),
        child: caption,
      );
    },
  );
}

/// 选择菜单从实际锚点缩放淡入，M3 使用更短的缩放行程。
class _SelectTransition extends PopupTransition {
  const _SelectTransition();
  @override
  Widget build(BuildContext context, animation, Widget child) {
    final progress = animation.drive(CurveTween(curve: Curves.easeOut));
    return FadeTransition(
      opacity: progress,
      child: ScaleTransition(
        alignment: Popup.watch(context)?.geometry?.origin ?? Alignment.topCenter,
        scale: progress.drive(Tween(begin: context.useM3 ? .96 : .92, end: 1.0)),
        child: child,
      ),
    );
  }
}
