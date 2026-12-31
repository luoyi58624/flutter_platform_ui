part of 'index.dart';

/// 示例共用的按钮、文字和普通进退场样式。
abstract final class _Styles {
  static const Style slideIn = .new(
    opacity: 1,
    transform: .translateY(0),
    starting: .new(opacity: 0, transform: .translateY(-36)),
    transition: [
      .fields({.opacity, .transform, .bgColor}, .new(milliseconds: 400), Curves.easeOutCubic),
    ],
  );

  /// 从 Transition 内部读取当前位移，中途关闭也停在原地淡出。
  static Style fadeOut(BuildContext context) => .new(
    opacity: 0,
    transform: Div.of(context).element.currentStyle.box.transform,
    transition: const [
      .fields({.opacity, .bgColor}, .new(milliseconds: 240), Curves.easeInOut),
    ],
  );

  static const Style heading = .new(fontSize: 20, fontWeight: .w700);
  static const Style hint = .new(fontSize: 14, lineHeight: 1.6, color: .new(0xff53647e));
  static const Style _button = .new(
    padding: .symmetric(horizontal: 18, vertical: 12),
    borderRadius: .all(.circular(10)),
    cursor: SystemMouseCursors.click,
    fontSize: 15,
    fontWeight: .w600,
    transition: [
      .fields({.opacity, .transform}, .new(milliseconds: 150)),
    ],
    onHover: .new(opacity: .88, transform: .translateY(-2)),
    onTap: .new(opacity: .72, transform: .scale(.96)),
    onDisabled: .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
    onFocusVisible: .new(outline: .new(outlineColor: .new(0xff2861dd), outlineWidth: 2, outlineOffset: 2)),
  );
  static final primary = _button.merge(const .new(bgColor: .new(0xff2861dd), color: .new(0xffffffff)));
  static final secondary = _button.merge(const .new(bgColor: .new(0xffedf3ff), color: .new(0xff2154bb)));

  static const Style block = .new(
    width: 220,
    height: 112,
    bgColor: .new(0xff6952c6),
    color: .new(0xffffffff),
    fontSize: 16,
    fontWeight: .w600,
    cursor: SystemMouseCursors.click,
    boxShadow: [.new(color: .new(0x406952c6), blurRadius: 24, offset: .new(0, 10))],
    onFocusVisible: .new(outline: .new(outlineColor: .new(0xff36257a), outlineWidth: 2, outlineOffset: 2)),
  );
}
