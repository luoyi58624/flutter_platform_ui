import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Button, SelectOptionState, SelectState, Input;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart' show Shortcut;
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart';

import '../input/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

part 'win7.dart';
part 'win10.dart';

/// Windows 组合框。经典窗口使用 24 像素高度和细边，`WinFluent` 区域使用 32 像素高度和粗边。
/// 用 [Select.options] 传入有独立业务值的候选。Fluent 非编辑单选框展开时，选中行原位覆盖触发器；
/// 经典窗口、搜索和多选沿边下拉，空间不足时自动翻转。显式 [Select.placement] 优先。
///
/// [Select.searchable] 为真时，编辑器一直保持焦点，输入只过滤候选，Enter 才提交。
/// F4 或 Alt+↓ 展开；上下键移动候选，Esc 取消。列表滚动、输入法及表单状态由基础选择器管理。
class WinSelectState<T extends Object> extends SelectState<T> {
  @override
  String get clearLabel => widget.clearLabel ?? '清除选择';

  @override
  Object get emptyText => widget.emptyText ?? '没有匹配的项目';

  @override
  double get menuMaxHeight => widget.menuMaxHeight ?? (widget.multiple ? 390 : 490);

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
    final padding = widget.panelStyle?.padding ?? _fluentInsets(context);
    return widget.panelStyle?.margin?.add(padding) ?? padding;
  }

  @override
  double resolveOptionExtent(BuildContext context) {
    final optionExtent = widget.optionExtent ?? 24;
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final skin = ControlSkin.of(context);
    // 标题采用经典 12 号字体，放大后的选择热区仍保留原来的 13 号行高预算。
    final size =
        scaler.scale(widget.optionStyle?.fontSize ?? (skin.fluent ? 14 : 13)) *
        (widget.optionStyle?.lineHeight ?? (skin.fluent ? 1.35 : 1.3));
    return math.max(skin.fluent ? math.max(32.0, optionExtent) : optionExtent, size + (skin.fluent ? 10 : 7));
  }

  @override
  Object? selectedMark(BuildContext context) =>
      widget.icons?.check ?? (widget.multiple ? WinIcon(.check, size: 15, color: ControlSkin.of(context).ink) : null);

  @override
  Widget buildPanel(BuildContext context, Widget child) {
    final skin = ControlSkin.of(context);
    final panel = skin.aero ? skin._win7Panel : _win10Panel(context, skin);
    return Div(style: panel.merge(widget.panelStyle), child: child);
  }

  @override
  Style buildOptionStyle(BuildContext context, SelectOptionState<T> option) {
    final skin = ControlSkin.of(context);
    final selected = option.selected && (widget.multiple || !skin.classic);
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
      padding: .symmetric(horizontal: skin.fluent ? (widget.multiple ? 6 : 12) - inset : 4),
      margin: skin.fluent ? .symmetric(horizontal: inset, vertical: ratio.round() / ratio) : EdgeInsets.zero,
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
    ).merge(widget.optionStyle);
  }

  /// 尾部操作与列表共用选择器的唯一焦点，清除时不冒泡成再次展开。
  /// 有清除按钮时才分配第二个槽；同时把实际占宽返回给摘要排版，避免对标题再做一次布局回调。
  ({Widget child, double width}) _suffix(BuildContext context, ControlSkin skin, double space) {
    Widget glyph(WinSymbol icon, double size) =>
        WinIcon(icon, size: size, color: widget.disabled ? skin.disabledInk : skin.controlInk);
    final showClear = canClear && space >= 50;
    final actionArrow = space >= 24 && widget.searchable && enabled;
    final width = space < 12 ? 0.0 : math.min(actionArrow || !skin.classic ? 24.0 : 16.0, space);
    if (width == 0) return (child: const SizedBox.shrink(), width: 0);
    Widget arrow() {
      if (widget.icons case final icons?) return Div(child: isOpen ? icons.collapse : icons.expand);
      if (!skin.classic) return glyph(isOpen ? .up : .down, 12);
      // 原生箭头按小图标档位而非字号放大，175% 下也只约 11 个物理像素宽。
      final ratio = MediaQuery.devicePixelRatioOf(context);
      return WinIcon(
        .down,
        size: (ratio < 1.5 ? 10 : 14) / ratio,
        color: skin.dark ? (widget.disabled ? skin.muted : skin.ink) : .new(widget.disabled ? 0xffa4a4a4 : 0xff333333),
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
        ? action(isOpen ? '折叠列表' : '展开列表', arrow(), toggle)
        : SizedBox(
            width: width,
            child: Center(child: arrow()),
          );
    if (!showClear) return (child: drop, width: width);
    return (
      width: width + 24,
      child: Row(
        mainAxisSize: .min,
        children: [
          action(clearLabel, widget.icons == null ? glyph(.close, 12) : Div(child: widget.icons!.close), clear),
          drop,
        ],
      ),
    );
  }

  /// 编辑与普通、展开与折叠共四种基础外观；局部覆盖和文字缩放不进入共享缓存。
  static final _surfaces = List.generate(4, (_) => Expando<Style>(), growable: false);
  static const _caption = Style(maxLines: 1, softWrap: false, textOverflow: .ellipsis);

  Style _triggerStyle(ControlSkin skin, bool open) {
    final surface = skin.classic ? _win10Trigger(skin, open) : _customTrigger(skin, open);
    return surface.copyWith(
      height: skin.controlHeight,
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
      cursor: widget.searchable ? SystemMouseCursors.text : SystemMouseCursors.basic,
      userSelect: widget.searchable ? null : UserSelect.none,
    );
  }

  @override
  Widget buildDefaultTrigger(BuildContext context) {
    final skin = ControlSkin.of(context);
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final style = widget.style;
    final size = scaler.scale(style?.fontSize ?? skin.controlFontSize);
    final height = math.max(skin.controlHeight, size * 1.35 + (skin.fluent ? 10 : 6));
    final cache = _surfaces[(widget.searchable ? 2 : 0) + (isOpen ? 1 : 0)];
    final base = cache[skin] ??= _triggerStyle(skin, isOpen);
    final appearance = (height == base.height ? base : base.copyWith(height: height)).merge(style);
    if (widget.searchable) {
      return Input(
        key: searchInputKey,
        modelValue: queryModel,
        focusNode: triggerFocusNode,
        autofocus: widget.autofocus,
        readOnly: widget.readOnly,
        disabled: widget.disabled,
        placeholder: isOpen && value != null ? displayText : widget.placeholder,
        style: appearance,
        onPressed: (_) => open(),
        onChanged: setQuery,
        onKeyEvent: handleKey,
        onSubmitted: (_) => chooseActive(),
        themeData: WinInputThemeData(
          suffix: LayoutBuilder(builder: (context, box) => _suffix(context, skin, box.maxWidth).child),
        ),
      );
    }

    final label = displayText;

    // 只在调用者指定了图形尺寸时为收起的单选框保留前导位置。
    final selectedLeadingWidth = widget.style?.iconSize;
    final leading = widget.multiple || selectedLeadingWidth == null ? null : selectedOption?.leading;
    return buildTriggerBox(
      style: appearance,
      repeatKeys: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final tail = _suffix(context, skin, (box.maxWidth - 12).clamp(0, 52));
          final space = box.maxWidth - tail.width;
          final showLeading = leading != null && space >= selectedLeadingWidth! + size + 2;
          return Row(
            children: [
              if (showLeading)
                ExcludeSemantics(
                  child: Div(
                    style: .new(width: selectedLeadingWidth + 2, padding: const .only(right: 2), alignment: .center),
                    child: leading,
                  ),
                ),
              Expanded(
                child: ExcludeSemantics(
                  child: Div(
                    style: label.isEmpty ? _caption.copyWith(color: skin.muted) : _caption,
                    child: label.isEmpty
                        ? widget.placeholder
                        : selectedCaption(
                            context,
                            label,
                            showLeading ? space - selectedLeadingWidth - 2 : space,
                            field: appearance,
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

  /// 桌面快捷键不拦截组字、只读值或窗口的 Alt+F4。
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

extension<T extends Object> on WinSelectState<T> {
  // 自绘触发器用于 Aero、Fluent 和高对比度，桌面 Win10 使用系统按钮表面。
  Style _customTrigger(ControlSkin skin, bool open) {
    final weight = skin.fluent || skin.contrast ? 2.0 : 1.0;
    final line = Border.all(borderWidth: weight, borderColor: skin.stroke);
    final active = Style(border: line);
    return .new(
      options: skin.fluent ? WinSelectState._fluentEdges : null,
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
}
