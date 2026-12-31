import 'package:core_widgets/cores.dart' show Div;
import 'package:flutter/widgets.dart';

/// Profile 和结构测试共用的输入。两端在计时帧内同步生成声明，不预建节点。
enum MountCase {
  empty,
  emptyStyle,
  width,
  height,
  size,
  large,
  tight,
  fill,
  alpha,
  color,
  transparent,
  text,
  styled,
  han,
  mixed,
  rich,
  label,
  list;

  static const ink = Color(0xff0066cc);
  static const textStyle = TextStyle(color: .new(0xff000000), fontSize: 15, height: 1.2, leadingDistribution: .even);

  /// 保持整个容器在视口内；控件树从空占位切入，不把上一批的退场计入本次。
  Widget batch(String arm, String mode, int count, {ScrollController? scroll}) {
    if (this == .list) {
      return SizedBox(
        width: 320,
        height: 320,
        child: arm == 'control'
            ? null
            : ListView.builder(
                controller: scroll,
                scrollCacheExtent: const .pixels(0),
                itemCount: count,
                itemExtent: 32,
                padding: .zero,
                itemBuilder: (_, index) => _item(arm == 'div', index),
              ),
      );
    }
    if (arm == 'control') return Wrap(direction: .vertical);
    final div = arm == 'div';
    // 三条主路径显式复用 const 声明；其他复用组同样在整个进程里只创建一份 Widget。
    final rows = mode == 'shared'
        ? List<Widget>.filled(count, switch (this) {
            .size => div ? const Div(style: .new(width: 48, height: 8)) : const SizedBox(width: 48, height: 8),
            .color =>
              div
                  ? const Div(style: .new(width: 48, height: 8, bgColor: ink))
                  : const SizedBox(width: 48, height: 8, child: ColoredBox(color: ink)),
            .text =>
              div
                  ? const Div(style: .new(maxLines: 1), child: 'Ag')
                  : const Text('Ag', style: textStyle, textScaler: .noScaling, maxLines: 1),
            _ => _row(div, 0),
          })
        : List<Widget>.generate(count, (i) => _row(div, mode == 'equal' ? 0 : i));
    return Wrap(direction: .vertical, children: rows);
  }

  Widget _row(bool div, int i) {
    final w = (this == .large ? 120.0 : 48.0) + i % 3;
    final h = (this == .large ? 32.0 : 8.0) + i % 2;
    final color = Color(
      (this == .alpha
              ? 0x800066cc
              : this == .transparent
              ? 0x000066cc
              : 0xff0066cc) +
          i,
    );
    switch (this) {
      case .empty:
        return div ? Div() : SizedBox();
      case .emptyStyle:
        return div ? Div(style: .new()) : SizedBox();
      case .width:
        return SizedBox(
          height: 8,
          child: div ? Div(style: .new(width: w)) : SizedBox(width: w),
        );
      case .height:
        return SizedBox(
          width: 48,
          child: div ? Div(style: .new(height: h)) : SizedBox(height: h),
        );
      case .size:
      case .large:
        return div
            ? Div(
                style: .new(width: w, height: h),
              )
            : SizedBox(width: w, height: h);
      case .tight:
        return SizedBox(
          width: w,
          height: h,
          child: div
              ? Div(
                  style: .new(width: w, height: h),
                )
              : SizedBox(width: w, height: h),
        );
      case .fill:
      case .alpha:
        return SizedBox(
          width: 48,
          height: 8,
          child: div ? Div(style: .new(bgColor: color)) : ColoredBox(color: color),
        );
      case .color:
      case .transparent:
        return div
            ? Div(
                style: .new(width: w, height: h, bgColor: color),
              )
            : SizedBox(
                width: w,
                height: h,
                child: ColoredBox(color: color),
              );
      case .text:
      case .han:
      case .mixed:
      case .styled:
      case .rich:
        final sample = switch (this) {
          .han => '文字',
          .mixed => 'A中g',
          _ => 'Ag',
        };
        final value = i == 0 ? sample : '$sample$i';
        final colored = this == .styled;
        if (div) {
          return Div(
            child: value,
            style: .new(maxLines: 1, fontSize: colored ? 16 : null, color: colored ? color : null),
          );
        }
        final face = colored ? textStyle.copyWith(fontSize: 16, color: color) : textStyle;
        return this == .rich
            ? RichText(
                text: TextSpan(text: value, style: face),
                maxLines: 1,
              )
            : Text(value, style: face, textScaler: .noScaling, maxLines: 1);
      case .label:
        return div
            ? Div(
                child: 'Ag',
                style: .new(width: 64, height: 24, bgColor: color, maxLines: 1, alignment: .center),
              )
            : SizedBox(
                width: 64,
                height: 24,
                child: ColoredBox(
                  color: color,
                  child: const Center(
                    child: Text('Ag', style: textStyle, textScaler: .noScaling, maxLines: 1),
                  ),
                ),
              );
      case .list:
        throw StateError('ListView 按需创建行');
    }
  }

  /// 两端都只做按压反馈，不发业务点击；行高由列表指定，文本左侧居中。
  Widget _item(bool div, int index) {
    const base = Color(0xffdfedff);
    const padding = EdgeInsets.symmetric(horizontal: 8);
    final title = 'Row $index';
    if (div) {
      return Div(
        style: const .new(
          bgColor: base,
          padding: padding,
          alignment: .centerLeft,
          onTap: .new(bgColor: ink),
        ),
        child: title,
      );
    }
    var pressed = false;
    return StatefulBuilder(
      builder: (_, update) => Listener(
        behavior: .opaque,
        onPointerDown: (_) => update(() => pressed = true),
        onPointerUp: (_) => update(() => pressed = false),
        onPointerCancel: (_) => update(() => pressed = false),
        child: ColoredBox(
          color: pressed ? ink : base,
          child: Padding(
            padding: padding,
            child: Align(
              alignment: .centerLeft,
              child: Text(title, style: textStyle),
            ),
          ),
        ),
      ),
    );
  }
}
