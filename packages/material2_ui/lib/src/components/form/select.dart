import 'dart:math' as math;

import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Select, SelectOptionState, SelectState;
import 'package:flutter/animation.dart' as flutter show Animation;
import 'package:flutter/services.dart' show TextInputConfiguration;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../commons/row_ink.dart';
import '../../theme.dart';
import '../basic/icon.dart';
import '../basic/icon_button.dart';
import '../data/menu.dart';
import '../data/menu_item.dart';
import 'input.dart';
import 'input_appearance.dart';

/// Material 2 下拉选择。44 为基准高度，大字号按正文增高；业务值、搜索、键盘、虚拟列表和表单由基础 Select 统一管理。
class M2Select<T extends Object> extends Select<T> {
  const M2Select({
    super.key,
    required super.options,
    super.value,
    super.modelValue,
    super.onChanged,
    super.searchable,
    super.clearable,
    super.clearLabel = '清除选择',
    super.disabled,
    super.readOnly,
    super.focusNode,
    super.autofocus,
    super.placeholder,
    super.semanticLabel,
    super.emptyText,
    super.filter,
    super.triggerBuilder,
    super.style,
    super.panelStyle,
    super.optionStyle,
    super.optionExtent,
    super.menuMaxHeight,
    super.menuWidth,
    super.placement,
    super.transition = const _SelectTransition(),
    super.onQueryChanged,
    super.onOpenChanged,
    this.themeData,
    this.error = false,
  });

  const M2Select.multi({
    super.key,
    required super.options,
    super.values,
    super.modelValues,
    super.onValuesChanged,
    super.min,
    super.max,
    super.searchable,
    super.clearable,
    super.clearLabel = '清除选择',
    super.disabled,
    super.readOnly,
    super.focusNode,
    super.autofocus,
    super.placeholder,
    super.semanticLabel,
    super.emptyText,
    super.filter,
    super.triggerBuilder,
    super.style,
    super.panelStyle,
    super.optionStyle,
    super.optionExtent,
    super.menuMaxHeight,
    super.menuWidth,
    super.placement,
    super.transition = const _SelectTransition(),
    super.onQueryChanged,
    super.onOpenChanged,
    this.themeData,
    this.error = false,
  }) : super.multi();

  /// 和文本、数字输入共享填充/描边设置。
  final M2InputThemeData? themeData;

  /// 只改变描边；错误文案仍由外部 FormItem 的唯一错误槽展示。
  final bool error;

  @override
  SelectState<T> createState() => _M2SelectState<T>();

  @override
  Widget buildTrigger(BuildContext context, SelectState<T> state) {
    if (triggerBuilder != null) return triggerBuilder!(context, state);
    final view = state is _M2SelectState<T> ? state : null;
    final inherited = Div.of(context).getVar<Style>(M2Select);
    final local = inherited?.merge(style) ?? style;
    final compact = InputAppearance.isCompact(context, local?.vars, themeData);
    final inputPadding = searchable ? Div.of(context).getVar<Style>(M2Input)?.padding : null;
    final fieldStyle = Style(
      direction: Directionality.of(context),
      alignment: AlignmentDirectional.centerStart,
      minWidth: 120,
      // 尾部热区本身已包住图标，两种选择器无需再在箭头外添加输入框默认留白。
      padding: inputPadding ?? EdgeInsetsDirectional.only(start: compact ? 8 : 12),
    ).merge(local);
    final invalid = error || InputAppearance.hasError(context, state.validationError);
    if (searchable) {
      Widget editor(String? hint) => ListenableBuilder(
        listenable: state.triggerFocusNode,
        builder: (context, _) => M2Input(
          key: state.searchInputKey,
          inlineRules: state.isOpen || state.triggerFocusNode.hasFocus || state.values.isEmpty ? null : view?._summary,
          modelValue: state.queryModel,
          focusNode: state.triggerFocusNode,
          autofocus: autofocus,
          readOnly: readOnly,
          disabled: disabled,
          placeholder: hint,
          themeData: themeData,
          error: invalid,
          style: fieldStyle,
          inputConfiguration: TextInputConfiguration(inputAction: .search),
          onPressed: (_) => state.open(),
          onChanged: state.setQuery,
          onKeyEvent: state.handleKey,
          onSubmitted: (_) => state.chooseActive(),
          suffix: LayoutBuilder(
            builder: (context, constraints) => _actions(context, state, constraints.maxWidth, compact),
          ),
        ),
      );
      final showSelection = state.isOpen && (!multiple || state.query.isEmpty) && state.values.isNotEmpty;
      final hint = showSelection ? state.displayText : placeholder;
      if (!multiple || view == null) return editor(hint);
      // 保持编辑根稳定。只在打开且无检索草稿时按当帧约束计算占位摘要，不监听滚动或修改输入值。
      return LayoutBuilder(
        builder: (context, constraints) =>
            editor(showSelection ? view._searchHint(context, constraints, fieldStyle, themeData, compact, hint) : hint),
      );
    }
    final appearance = InputAppearance.resolve(
      context,
      style: fieldStyle,
      themeData: themeData,
      error: invalid,
      disabled: disabled,
    );
    void key(KeyEventDetails event) {
      if (state.handleKey(state.triggerFocusNode, event.originalEvent) == .handled) {
        event.preventDefault();
        event.stopPropagation();
      }
    }

    final text = state.displayText;
    return Div(
      focusNode: state.triggerFocusNode,
      autofocus: autofocus,
      disabled: disabled,
      style: appearance.field,
      event: Event(
        onTap: (event) {
          if (!event.defaultPrevented) state.toggle();
        },
        onKeyDown: key,
        onKeyUp: key,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Expanded(
              child: ExcludeSemantics(
                child: view != null && text.length >= 3
                    ? view._summaryLine(text)
                    : Div(
                        style: Style(
                          maxLines: 1,
                          textOverflow: .ellipsis,
                        ).merge(state.values.isEmpty ? appearance.placeholder : null),
                        child: text.isEmpty ? placeholder : text,
                      ),
              ),
            ),
            _actions(context, state, constraints.maxWidth, appearance.compact),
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
  Widget _actions(BuildContext context, SelectState<T> state, double available, bool compact) {
    final icons = M2PlatformIcons.resolve(context);
    final clear = state.canClear;
    final arrow = identical(icons, const M2PlatformIcons())
        ? (state.isOpen ? Icons.arrow_drop_up : Icons.arrow_drop_down)
        : (state.isOpen ? icons?.collapse : icons?.expand);
    final width = searchable
        ? _searchActionWidth(available, clear, compact)
        : InputAppearance.actionWidth(available, count: (clear ? 1 : 0) + (arrow != null ? 1 : 0), compact: compact);
    Style action(double size) => Style(width: size, height: size, iconSize: compact ? 20 : 24);
    Widget label(String text) => FittedBox(
      fit: .scaleDown,
      child: Div(child: text),
    );
    return Row(
      mainAxisSize: .min,
      children: [
        if (clear)
          StopPropagation(
            child: M2IconButton(
              icon: icons?.close ?? label('清除'),
              tooltip: clearLabel,
              style: action(math.min(width, 40)),
              onTap: (event) {
                event.stopPropagation();
                state.clear();
              },
            ),
          ),
        if (searchable)
          M2IconButton(
            key: const ValueKey('select-toggle'),
            style: action(width),
            icon: arrow ?? label(state.isOpen ? '收起' : '展开'),
            tooltip: state.isOpen ? '收起选项' : '展开选项',
            disabled: !state.enabled,
            onTap: (event) {
              event.stopPropagation();
              state.toggle();
            },
          )
        else if (arrow != null)
          ExcludeSemantics(
            child: Div(
              style: Style(width: width, alignment: .center),
              child: arrow,
            ),
          ),
      ],
    );
  }

  @override
  Widget buildPanel(BuildContext context, Widget child) {
    // 在选色前就带入局部面板底色。选择器按触发器定宽，不继承命令菜单的宽度下限。
    final style = M2Menu.styleFor(
      context,
      style: .new(style: panelStyle),
    ).style!.copyWith(width: panelStyle?.width, minWidth: panelStyle?.minWidth, maxWidth: panelStyle?.maxWidth);
    // 不改业务指定的内边距。横屏软键盘上方只够展示一项时，优先留给选项本身。
    if (panelStyle?.padding != null || style.padding != const EdgeInsets.symmetric(vertical: 8)) {
      return Div(style: style, child: child);
    }
    final extent = math.max(optionExtent, MediaQuery.textScalerOf(context).scale(24) + 24);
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
      style: optionStyle,
    );
    final base = M2MenuItem.styleFor(context, item);
    // 选项本身不接收键盘焦点，使用菜单已校正过的同一层焦点色。
    final active = option.active ? base.onFocusVisible?.bgColor : null;
    return base.copyWith(onSelected: null, bgColor: active ?? base.bgColor).merge(optionStyle);
  }

  @override
  Widget decorateOption(BuildContext context, SelectOptionState<T> option, Div row) => M2RowInk.ripple(row);

  @override
  Object? selectedMark(BuildContext context) => M2PlatformIcons.resolve(context)?.check;
}

/// 默认配色安装在整个选择器外，触发器和根 Overlay 的候选使用同一份环境。
class _M2SelectState<T extends Object> extends SelectState<T> {
  /// 仅搜索器自身的操作有确定尺寸；自定义触发器、用户的前后缀不经过此路径。
  String _searchHint(
    BuildContext context,
    BoxConstraints constraints,
    Style style,
    M2InputThemeData? theme,
    bool compact,
    String text,
  ) {
    final inputStyle = Div.of(context).getVar<Style>(M2Input);
    final appearance = InputAppearance.resolve(context, style: inputStyle?.merge(style) ?? style, themeData: theme);
    final direction = Directionality.of(context);
    final width = appearance.availableWidth(constraints, direction);
    final padding = appearance.field.padding!.resolve(direction);
    final (start, end) = direction == .rtl ? (padding.right, padding.left) : (padding.left, padding.right);
    final slot = width - InputAppearance.contentReserve(width);
    final (:edge, :gap) = InputAppearance.slotInsets(slot, end);
    final clear = canClear;
    final button = M2Select._searchActionWidth(slot - edge - gap, clear, compact);
    final budget = width - start - edge - gap - (clear ? 2 : 1) * button - (appearance.caret.width ?? 1.5);
    return selectedCaption(context, text, budget, field: appearance.field);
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
        style: const Style(maxLines: 1, textOverflow: .ellipsis),
        child: caption,
      );
    },
  );

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) => super.build(context));
}

/// 旧版选择器从实际锚点 92% 缩放淡入，不采用连接式 Dropdown 的大范围位移。
class _SelectTransition extends PopupTransition {
  const _SelectTransition();
  @override
  Widget build(BuildContext context, flutter.Animation<double> animation, Widget child) {
    final progress = animation.drive(CurveTween(curve: Curves.easeOut));
    return FadeTransition(
      opacity: progress,
      child: ScaleTransition(
        alignment: Popup.watch(context)?.geometry?.origin ?? Alignment.topCenter,
        scale: progress.drive(Tween(begin: .92, end: 1.0)),
        child: child,
      ),
    );
  }
}
