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
/// 用 [options] 传入有独立业务值的候选。Fluent 非编辑单选框展开时，选中行原位覆盖触发器；
/// 经典窗口、搜索和多选沿边下拉，空间不足时自动翻转。显式 [placement] 优先。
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
    this.selectedLeadingWidth,
    super.placement,
  }) : assert(selectedLeadingWidth == null || selectedLeadingWidth > 0 && selectedLeadingWidth < double.infinity);

  /// 单选框收起时保留前导图形的宽度（例如颜色样本）。默认只显示文字；
  /// 搜索输入和多选摘要不添加图形，空间不足时优先保留文字。
  final double? selectedLeadingWidth;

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
  }) : selectedLeadingWidth = null,
       super.multi();

  @override
  SelectState<T> createState() => _ComboState<T>();

  // 只对齐直角装饰，不能让触发框和候选各自取整后带着文字错开。
  static const _fluentEdges = StyleOptions(snapDecoration: true, isAntiAlias: false);

  /// 上下各留同样多的物理像素，定位和实际内边距必须共用这一结果。
  static EdgeInsets _fluentInsets(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return .symmetric(vertical: (5 * ratio).round() / ratio);
  }

  @override
  EdgeInsetsGeometry? selectedItemInsets(BuildContext context) {
    if (!ControlSkin.of(context).fluent) return null;
    final padding = panelStyle?.padding ?? _fluentInsets(context);
    return panelStyle?.margin?.add(padding) ?? padding;
  }

  @override
  double resolveOptionExtent(BuildContext context) {
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final skin = ControlSkin.of(context);
    // 标题采用经典 12 号字体，放大后的选择热区仍保留原来的 13 号行高预算。
    final size =
        scaler.scale(optionStyle?.fontSize ?? (skin.fluent ? 14 : 13)) *
        (optionStyle?.lineHeight ?? (skin.fluent ? 1.35 : 1.3));
    return math.max(skin.fluent ? math.max(32.0, optionExtent) : optionExtent, size + (skin.fluent ? 10 : 7));
  }

  @override
  Object? selectedMark(BuildContext context) =>
      multiple ? WinIcon(.check, size: 15, color: ControlSkin.of(context).ink) : null;

  @override
  Widget buildPanel(BuildContext context, Widget child) {
    final skin = ControlSkin.of(context);
    final edge = skin.dark
        ? 0xff636363
        : skin.fluent
        ? 0xffd1d1d1
        : 0xffbfbfbf;
    return Div(
      style: Style(
        options: skin.fluent
            ? _fluentEdges
            : skin.classic
            ? ControlSkin.nativeEdges
            : null,
        bgColor: skin.fluent && !skin.contrast ? Color(skin.dark ? 0xff303030 : 0xfff2f2f2) : skin.paper,
        color: skin.controlInk,
        border: .all(borderColor: skin.classic || skin.contrast ? skin.editEdge : .new(edge)),
        padding: skin.fluent ? _fluentInsets(context) : const .all(1),
        fontFamily: skin.controlFamily,
        fontSize: skin.controlFontSize,
        lineHeight: 1.3,
        boxShadow: skin.aero ? const [BoxShadow(color: Color(0x40000000), blurRadius: 7, offset: Offset(2, 3))] : null,
      ).merge(panelStyle),
      child: child,
    );
  }

  @override
  Style buildOptionStyle(BuildContext context, SelectOptionState<T> option) {
    final skin = ControlSkin.of(context);
    final selected = option.selected && (multiple || !skin.classic);
    final shade = selected
        ? Color.lerp(skin.accent, skin.paper, skin.dark ? .42 : .60)
        : option.active
        ? Color(skin.dark ? 0xff464646 : 0xffd9d9d9)
        : null;
    final classicHighlight = (!skin.fluent || skin.contrast) && option.active;
    final highlight = skin.contrast
        ? skin.ink
        : skin.classic
        ? skin.hotEdge
        : skin.accent;
    final foreground = skin.contrast
        ? skin.paper
        : skin.classic
        ? skin.onHot
        : skin.onAccent;
    // 左右留白按同一个物理宽度取整，再从内边距扣回差值。175% 下两边都是 4 px，
    // 同时文字起点仍与收起时的 12 个逻辑像素完全一致。
    final ratio = skin.fluent ? MediaQuery.devicePixelRatioOf(context) : 1.0;
    final inset = skin.fluent ? (2 * ratio).round() / ratio : 0.0;
    return Style(
      options: skin.fluent ? _fluentEdges : null,
      direction: Directionality.of(context),
      alignment: AlignmentDirectional.centerStart,
      padding: .symmetric(horizontal: skin.fluent ? (multiple ? 6 : 12) - inset : 4),
      margin: skin.fluent ? .symmetric(horizontal: inset, vertical: ratio.round() / ratio) : EdgeInsets.zero,
      fontFamily: skin.controlFamily,
      fontSize: skin.controlFontSize,
      lineHeight: 1.3,
      userSelect: .none,
      bgColor: classicHighlight ? highlight : shade,
      color: classicHighlight ? foreground : skin.controlInk,
      onHover: selected && skin.fluent && !skin.contrast ? .new(bgColor: skin.selectedHover) : null,
      cursor: SystemMouseCursors.basic,
      onTap: classicHighlight
          ? .new(bgColor: highlight, color: foreground)
          : .new(bgColor: .new(skin.dark ? 0xff666666 : 0xffbdbdbd)),
      onDisabled: .new(color: skin.disabledInk, iconColor: skin.disabledInk),
    ).merge(optionStyle);
  }

  /// 尾部操作与列表共用选择器的唯一焦点，清除时不冒泡成再次展开。
  /// 有清除按钮时才分配第二个槽；同时把实际占宽返回给摘要排版，避免对标题再做一次布局回调。
  ({Widget child, double width}) _suffix(BuildContext context, SelectState<T> state, ControlSkin skin, double space) {
    Widget glyph(WinSymbol icon, double size) =>
        WinIcon(icon, size: size, color: disabled ? skin.disabledInk : skin.controlInk);
    final clear = state.canClear && space >= 50;
    final actionArrow = space >= 24 && searchable && state.enabled;
    final width = space < 12 ? 0.0 : math.min(actionArrow || !skin.classic ? 24.0 : 16.0, space);
    if (width == 0) return (child: const SizedBox.shrink(), width: 0);
    Widget arrow() {
      if (!skin.classic) return glyph(state.isOpen ? .up : .down, 12);
      // 原生箭头按小图标档位而非字号放大，175% 下也只约 11 个物理像素宽。
      final ratio = MediaQuery.devicePixelRatioOf(context);
      return WinIcon(
        .down,
        size: (ratio < 1.5 ? 10 : 14) / ratio,
        color: skin.dark ? (disabled ? skin.muted : skin.ink) : .new(disabled ? 0xffa4a4a4 : 0xff333333),
      );
    }

    Widget action(String label, Widget icon, VoidCallback run) => Div(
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
      child: icon,
    );
    final drop = actionArrow
        ? action(state.isOpen ? '折叠列表' : '展开列表', arrow(), state.toggle)
        : SizedBox(
            width: width,
            child: Center(child: arrow()),
          );
    if (!clear) return (child: drop, width: width);
    return (
      width: width + 24,
      child: Row(mainAxisSize: .min, children: [action(clearLabel, glyph(.close, 12), state.clear), drop]),
    );
  }

  /// 编辑与普通、展开与折叠共四种基础外观；局部覆盖和文字缩放不进入共享缓存。
  static final _surfaces = List.generate(4, (_) => Expando<Style>(), growable: false);
  static const _caption = Style(maxLines: 1, softWrap: false, textOverflow: .ellipsis);

  Style _triggerStyle(ControlSkin skin, bool open) {
    final Style surface;
    if (skin.classic) {
      // 可编辑框保留白底，非编辑框才使用与普通按钮相同的灰底。展开时保持按压反馈。
      if (searchable) {
        final active = Style(border: .all(borderColor: skin.hotEdge));
        surface = .new(
          options: ControlSkin.nativeEdges,
          border: open ? active.border : .all(borderColor: skin.editEdge),
          onHover: .new(border: .all(borderColor: skin.editHover)),
          onFocus: active,
        );
      } else {
        surface = skin.pushSurface.copyWith(
          onFocusVisible: Style(
            outline: .new(outlineColor: skin.controlInk, outlineStyle: .dotted, outlineWidth: 1, outlineOffset: -3),
          ),
          onHover: open ? skin.pushed : skin.pushSurface.onHover,
          bgColor: open ? skin.pushed.bgColor : skin.pushSurface.bgColor,
          border: open ? skin.pushed.border : skin.pushSurface.border,
        );
      }
    } else {
      final weight = skin.fluent || skin.contrast ? 2.0 : 1.0;
      final line = Border.all(borderWidth: weight, borderColor: skin.stroke);
      final active = Style(border: line);
      surface = .new(
        options: skin.fluent ? _fluentEdges : null,
        color: skin.ink,
        bgColor: skin.paper,
        border: open
            ? line
            : .all(
                borderWidth: weight,
                borderColor: skin.contrast ? skin.ink : .new(skin.dark ? 0xff898989 : 0xff999999),
              ),
        onHover: .new(
          border: .all(borderWidth: weight, borderColor: skin.fluent ? skin.ink : skin.stroke),
        ),
        onFocusVisible: active,
        onFocus: active,
        onDisabled: .new(
          color: skin.muted,
          border: .all(borderWidth: weight, borderColor: skin.muted),
        ),
      );
    }
    return surface.copyWith(
      height: skin.controlHeight,
      fontFamily: skin.controlFamily,
      fontSize: skin.controlFontSize,
      lineHeight: 1.3,
      padding: EdgeInsetsDirectional.only(
        start: skin.fluent
            ? 12
            : skin.classic
            ? 3
            : 5,
        end: skin.fluent ? 5 : 1,
      ),
      alignment: AlignmentDirectional.centerStart,
      cursor: searchable ? SystemMouseCursors.text : SystemMouseCursors.basic,
      userSelect: searchable ? null : UserSelect.none,
    );
  }

  @override
  Widget buildTrigger(BuildContext context, SelectState<T> state) {
    final skin = ControlSkin.of(context);
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final size = scaler.scale(style?.fontSize ?? skin.controlFontSize);
    final height = math.max(skin.controlHeight, size * 1.35 + (skin.fluent ? 10 : 6));
    final cache = _surfaces[(searchable ? 2 : 0) + (state.isOpen ? 1 : 0)];
    final base = cache[skin] ??= _triggerStyle(skin, state.isOpen);
    final appearance = (height == base.height ? base : base.copyWith(height: height)).merge(style);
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
        suffix: LayoutBuilder(builder: (context, box) => _suffix(context, state, skin, box.maxWidth).child),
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
    final leading = selectedLeadingWidth == null ? null : state.selectedOption?.leading;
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
        builder: (context, box) {
          final tail = _suffix(context, state, skin, (box.maxWidth - 12).clamp(0, 52));
          final space = box.maxWidth - tail.width;
          final showLeading = leading != null && space >= selectedLeadingWidth! + size + 2;
          return Row(
            children: [
              if (showLeading)
                ExcludeSemantics(
                  child: Div(
                    style: .new(width: selectedLeadingWidth! + 2, padding: const .only(right: 2), alignment: .center),
                    child: leading,
                  ),
                ),
              Expanded(
                child: ExcludeSemantics(
                  child: Div(
                    style: label.isEmpty ? _caption.copyWith(color: skin.muted) : _caption,
                    child: label.isEmpty
                        ? placeholder
                        : field.caption(
                            context,
                            label,
                            showLeading ? space - selectedLeadingWidth! - 2 : space,
                            appearance,
                          ),
                  ),
                ),
              ),
              tail.child,
            ],
          );
        },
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
