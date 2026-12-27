import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Button, Select, SelectOptionState, SelectState;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show Shortcut;
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart';

import 'input.dart';
import 'skin.dart';
import 'symbol.dart';

/// Windows 组合框。经典窗口使用 24 像素高度和细边，`WinFluent` 区域使用 32 像素高度和粗边。
/// 用 [options] 传入有独立业务值的候选，普通单选默认覆盖原控件展开。
///
/// [searchable] 为真时，编辑器一直保持焦点，输入只过滤候选，Enter 才提交。
/// F4 或 Alt+↓ 展开；上下键移动候选，Esc 取消。列表滚动、输入法及表单状态由基础选择器管理。
class WinComboBox<T extends Object> extends Select<T> {
  const WinComboBox({
    super.key,
    required super.options,
    super.value,
    super.modelValue,
    super.onChanged,
    super.searchable,
    super.disabled,
    super.readOnly,
    super.clearable,
    super.clearLabel = '清除选择',
    super.placeholder,
    super.semanticLabel,
    super.emptyText = '没有匹配的项目',
    super.focusNode,
    super.autofocus,
    super.filter,
    super.onQueryChanged,
    super.onOpenChanged,
    super.style,
    super.panelStyle,
    super.optionStyle,
    super.optionExtent = 24,
    super.menuMaxHeight = 490,
    super.menuWidth,
    PopupPlacement? placement,
  }) : super(placement: placement ?? (searchable ? null : PopupPlacement.center));

  /// 多选列表不在每次选择时关闭。触发器显示已选内容摘要，[min] 和 [max] 约束用户操作。
  const WinComboBox.multi({
    super.key,
    required super.options,
    super.values,
    super.modelValues,
    super.onValuesChanged,
    super.min,
    super.max,
    super.searchable,
    super.disabled,
    super.readOnly,
    super.clearable,
    super.clearLabel = '清除选择',
    super.placeholder,
    super.semanticLabel,
    super.emptyText = '没有匹配的项目',
    super.focusNode,
    super.autofocus,
    super.filter,
    super.onQueryChanged,
    super.onOpenChanged,
    super.style,
    super.panelStyle,
    super.optionStyle,
    super.optionExtent = 24,
    super.menuMaxHeight = 390,
    super.menuWidth,
    super.placement,
  }) : super.multi();

  @override
  SelectState<T> createState() => _ComboState<T>();

  @override
  double resolveOptionExtent(BuildContext context) {
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final fluent = ControlSkin.of(context).fluent;
    final size = scaler.scale(optionStyle?.fontSize ?? (fluent ? 14 : 13)) * (optionStyle?.lineHeight ?? 1.3);
    return math.max(fluent ? math.max(32.0, optionExtent) : optionExtent, size + (fluent ? 10 : 7));
  }

  @override
  Object? selectedMark(BuildContext context) =>
      multiple ? WinIcon(.check, size: 15, color: ControlSkin.of(context).ink) : null;

  @override
  Widget buildPanel(BuildContext context, Widget child) {
    final skin = ControlSkin.of(context);
    return Div(
      style: Style(
        bgColor: skin.fluent ? Color(skin.dark ? 0xff303030 : 0xfff2f2f2) : skin.paper,
        color: skin.ink,
        border: Border.all(borderColor: Color(skin.dark ? 0xff636363 : 0xffbfbfbf)),
        padding: skin.fluent ? const EdgeInsets.symmetric(horizontal: 2, vertical: 4) : const EdgeInsets.all(1),
        fontSize: skin.fluent ? 14 : 13,
        lineHeight: 1.3,
        boxShadow: skin.aero ? const [BoxShadow(color: Color(0x40000000), blurRadius: 7, offset: Offset(2, 3))] : null,
      ).merge(panelStyle),
      child: child,
    );
  }

  @override
  Style buildOptionStyle(BuildContext context, SelectOptionState<T> option) {
    final skin = ControlSkin.of(context);
    final selected = option.selected;
    final shade = selected
        ? Color.lerp(skin.accent, skin.paper, skin.dark ? .42 : .60)
        : option.active
        ? Color(skin.dark ? 0xff464646 : 0xffd9d9d9)
        : null;
    final classicHighlight = !skin.fluent && option.active;
    return Style(
      direction: Directionality.of(context),
      alignment: AlignmentDirectional.centerStart,
      padding: EdgeInsets.symmetric(horizontal: multiple || !skin.fluent ? 4 : 10),
      margin: skin.fluent ? const EdgeInsets.symmetric(vertical: 1) : EdgeInsets.zero,
      fontSize: skin.fluent ? 14 : 13,
      lineHeight: 1.3,
      userSelect: .none,
      bgColor: classicHighlight ? skin.accent : shade,
      color: classicHighlight ? skin.onAccent : skin.ink,
      cursor: SystemMouseCursors.basic,
      onTap: Style(bgColor: Color(skin.dark ? 0xff666666 : 0xffbdbdbd)),
      onDisabled: const Style(opacity: .44),
    ).merge(optionStyle);
  }

  /// 尾部操作与列表共用选择器的唯一焦点，清除时不冒泡成再次展开。
  Widget _suffix(SelectState<T> state, ControlSkin skin, double space) {
    Widget glyph(WinSymbol icon, double size) => WinIcon(icon, size: size, color: skin.ink);
    Widget action(String label, WinSymbol icon, VoidCallback run) => Div(
      style: const Style(
        width: 24,
        height: 24,
        alignment: .center,
        onHover: Style(bgColor: Color(0x187f7f7f)),
        onTap: Style(bgColor: Color(0x357f7f7f)),
      ),
      semantics: Semantics(label: label, button: true, onTap: run),
      event: Button.wrapEvent(
        event: Event(onTapDown: (e) => e.stopPropagation()),
        onTap: (e) {
          e.stopPropagation();
          run();
        },
      ),
      child: glyph(icon, 12),
    );
    return Row(
      mainAxisSize: .min,
      children: [
        if (state.canClear && space >= 50) action(clearLabel, .close, state.clear),
        if (space >= 24 && searchable && state.enabled)
          action(state.isOpen ? '折叠列表' : '展开列表', state.isOpen ? .up : .down, state.toggle)
        else if (space >= 12)
          SizedBox(
            width: math.min(24, space),
            child: Center(child: glyph(state.isOpen ? .up : .down, 12)),
          ),
      ],
    );
  }

  @override
  Widget buildTrigger(BuildContext context, SelectState<T> state) {
    final skin = ControlSkin.of(context);
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final size = skin.fluent ? 14.0 : 13.0;
    final height = math.max(
      skin.fluent ? 32.0 : 24.0,
      scaler.scale(style?.fontSize ?? size) * 1.35 + (skin.fluent ? 10 : 6),
    );
    final weight = skin.fluent || skin.contrast ? 2.0 : 1.0;
    final line = Border.all(borderWidth: weight, borderColor: skin.accent);
    final active = Style(border: line);
    final appearance = Style(
      height: height,
      fontSize: size,
      lineHeight: 1.3,
      padding: EdgeInsetsDirectional.only(start: skin.fluent ? 12 : 5, end: skin.fluent ? 5 : 1),
      alignment: AlignmentDirectional.centerStart,
      cursor: searchable ? SystemMouseCursors.text : SystemMouseCursors.basic,
      userSelect: searchable ? null : .none,
      color: skin.ink,
      bgColor: skin.paper,
      border: state.isOpen
          ? line
          : Border.all(
              borderWidth: weight,
              borderColor: skin.contrast ? skin.ink : Color(skin.dark ? 0xff898989 : 0xff999999),
            ),
      onHover: Style(
        border: Border.all(borderWidth: weight, borderColor: skin.fluent ? skin.ink : skin.accent),
      ),
      onFocusVisible: active,
      onFocus: active,
      onDisabled: const Style(opacity: .5),
    ).merge(style);

    if (searchable) {
      return WinInput(
        key: state.searchInputKey,
        modelValue: state.queryModel,
        focusNode: state.triggerFocusNode,
        autofocus: autofocus,
        readOnly: readOnly,
        disabled: disabled,
        placeholder: state.isOpen && state.values.isNotEmpty ? state.displayText : placeholder,
        style: appearance,
        onPressed: (_) => state.open(),
        onChanged: state.setQuery,
        onKeyEvent: state.handleKey,
        onSubmitted: (_) => state.chooseActive(),
        suffix: LayoutBuilder(builder: (_, box) => _suffix(state, skin, box.maxWidth)),
      );
    }

    void key(KeyEventDetails e) {
      if (state.handleKey(state.triggerFocusNode, e.originalEvent) == .handled) {
        e.preventDefault();
        e.stopPropagation();
      }
    }

    final label = state.displayText;
    final field = state as _ComboState<T>;
    return Div(
      focusNode: state.triggerFocusNode,
      autofocus: autofocus,
      disabled: disabled,
      style: appearance,
      event: Event(
        onTap: (e) {
          if (!e.defaultPrevented) state.toggle();
        },
        onKeyDown: key,
        onKeyUp: key,
        onKeyRepeat: key,
      ),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            Expanded(
              child: ExcludeSemantics(
                child: LayoutBuilder(
                  builder: (context, caption) => Div(
                    style: Style(
                      maxLines: 1,
                      softWrap: false,
                      textOverflow: .ellipsis,
                      color: label.isEmpty ? skin.muted : null,
                    ),
                    child: label.isEmpty ? placeholder : field.caption(context, label, caption.maxWidth, appearance),
                  ),
                ),
              ),
            ),
            _suffix(state, skin, (box.maxWidth - 12).clamp(0, 52)),
          ],
        ),
      ),
    );
  }
}

/// 桌面快捷键不拦截组字、只读值或窗口的 Alt+F4。
class _ComboState<T extends Object> extends SelectState<T> {
  String caption(BuildContext context, String source, double width, Style field) =>
      selectedCaption(context, source, width, field: field);

  @override
  KeyEventResult handleKey(FocusNode node, KeyEvent event) {
    if (enabled && event is KeyDownEvent && node.hasFocus && searchInputKey.currentState?.isComposing != true) {
      if (const Shortcut(.f4).matches(event)) {
        toggle();
        return .handled;
      }
      if (const Shortcut(.arrowDown, alt: true).matches(event)) {
        open();
        return .handled;
      }
      if (isOpen && const Shortcut(.arrowUp, alt: true).matches(event)) {
        close();
        return .handled;
      }
    }
    return super.handleKey(node, event);
  }
}
