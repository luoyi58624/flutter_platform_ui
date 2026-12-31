import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Components, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../app/index.dart';
import '../../skin/index.dart';

part 'win7.dart';
part 'win10.dart';

/// 同一外框供文本、搜索、数字编辑器使用；不会替换编辑状态或给正文另加焦点。
class InputFrame {
  // 仅复用没有局部声明的标准行。输入法、插入符、校验结果和按钮回调均留在编辑器内。
  static final _plain = Expando<Style>();
  static final _number = Expando<Style>();

  InputFrame(
    BuildContext context,
    Style? style, {
    required bool error,
    bool readOnly = false,
    bool singleLine = true,
    int? fixed,
    bool buttons = false,
  }) {
    final skin = ControlSkin.of(context);
    caret = Div.of(context).getVar<CaretStyle>(CaretStyle) ?? (Components.instance as WinComponents).caretStyle;
    final aero = skin.aero;
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    local = style?.resolveEnvironment(context);
    final font = skin.controlFontSize;
    final line = scaler.scale(local?.fontSize ?? font) * (local?.lineHeight ?? 20 / font);
    final cache = buttons ? _number : _plain;
    final standard = style == null && singleLine && !error && !readOnly && line == 20;
    final placeholder = Color(skin.dark ? 0xffb1b1b1 : 0xff707070);
    final cached = standard ? cache[skin] : null;
    if (cached != null) {
      frame = cached;
      hint = placeholder;
      return;
    }
    // 用户只换底色时，内置文字、图标和边框仍需可辨。未换底色时沿用预设，不重复测亮度。
    final fill = local?.bgColor;
    final luminance = fill == null
        ? null
        : Color.alphaBlend(fill, Div.maybeOf(context)?.currentBgColor ?? skin.paper).computeLuminance();
    Color readable(Color base, {double minimum = 4.5}) {
      if (luminance == null) return base;
      // 黑、白对比度相等的亮度为 sqrt(1.05 × .05) − .05。仅向更易读的一端微调预设。
      final contrast = luminance >= .17912878475 ? const Color(0xff000000) : const Color(0xffffffff);
      for (final amount in const [0.0, .25, .5, .75]) {
        final tone = amount == 0 ? base : Color.lerp(base, contrast, amount)!;
        final fg = tone.computeLuminance() + .05;
        final bg = luminance + .05;
        if (fg >= bg * minimum || bg >= fg * minimum) return tone;
      }
      return contrast;
    }

    final ink = local?.color ?? readable(skin.controlInk);
    final active = readable(error ? Color(skin.dark ? 0xffff9999 : 0xffbf2727) : skin.hotEdge, minimum: 3);
    final fluent = skin.fluent;
    final stroke = fluent || skin.contrast ? 2.0 : 1.0;
    // 多行框的清除键对齐首行字心，而不是紧贴上边框。
    if (!singleLine) {
      final top = local?.padding?.resolve(Directionality.of(context)).top ?? 4;
      clearTop = math.max(0, top + (line - 22) / 2);
    }
    final height = singleLine
        ? math.max(skin.controlHeight, line + (fluent ? 10 : 4))
        : fixed == null
        ? null
        : fixed * line + 8;
    hint = readable(placeholder);
    final decoration = aero ? skin._win7Field : skin._win10Field;
    final focused = Style(
      border: .all(borderColor: active, borderWidth: stroke),
      outline: decoration.outline ? .new(outlineColor: active, outlineWidth: 1) : null,
    );
    final edge = readable(decoration.edge, minimum: 3);
    final hover = error || decoration.outline
        ? active
        : fluent
        ? ink
        : readable(skin.editHover, minimum: 3);
    final inset = decoration.inset;
    frame = Style(
      // 单独覆盖边框色不应把经典输入框恢复成逻辑像素。显式 options 仍由下方 merge 优先。
      options: decoration.options,
      width: '100%',
      height: height,
      minHeight: 24,
      // 桌面搜索和设置使用更高的单行框。整行（含前后缀和清除按钮）共享同一字心。
      alignment: singleLine ? .center : null,
      fontSize: font,
      lineHeight: 20 / font,
      iconSize: 14,
      padding: buttons
          ? EdgeInsetsDirectional.only(start: fluent ? 9 : inset, end: fluent ? 3 : 1)
          : .symmetric(horizontal: fluent ? 11 : inset, vertical: singleLine ? 0 : 4),
      bgColor: readOnly && skin.classic ? skin.readOnlyFill : skin.paper,
      color: ink,
      iconColor: ink,
      border: .all(borderColor: error ? active : edge, borderWidth: stroke),
      borderRadius: decoration.radius,
      boxShadow: decoration.shadows,
      onHover: .new(
        border: .all(borderColor: hover, borderWidth: stroke),
      ),
      onFocus: focused,
      onFocusWithin: focused,
      onDisabled: .new(
        bgColor: skin.readOnlyFill,
        color: skin.disabledInk,
        iconColor: skin.disabledInk,
        cursor: SystemMouseCursors.forbidden,
        border: .all(borderColor: decoration.disabled, borderWidth: stroke),
        boxShadow: const [],
      ),
    ).merge(style);
    if (standard) cache[skin] = frame;
  }

  late final Style? local;
  late final CaretStyle? caret;
  late final Style frame;
  late final Color hint;
  double clearTop = 0;

  /// 附属按钮要在编辑根外读取约束，防止首帧把 padding 算两次。
  double width(BoxConstraints box) {
    final available = box.maxWidth;
    final requested = Style.resolveLength(local?.width, available) ?? available;
    final limit = Style.resolveLength(local?.maxWidth, available) ?? available;
    return box.constrainWidth(math.min(requested, limit));
  }
}

typedef _Field = ({
  StyleOptions options,
  Color edge,
  Color disabled,
  BorderRadius radius,
  double inset,
  bool outline,
  List<BoxShadow>? shadows,
});
