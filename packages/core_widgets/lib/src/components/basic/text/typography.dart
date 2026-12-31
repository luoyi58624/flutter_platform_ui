import '../../../styles/style/style.dart' show Style;
import '../../app/index.dart' show Tokens;
import 'text.dart';

/// 一级标题，实例样式按字段覆盖 [Tokens.h1]。
class H1 extends Text {
  const H1(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Symbol get styleToken => Tokens.h1;
}

/// 二级标题，实例样式按字段覆盖 [Tokens.h2]。
class H2 extends Text {
  const H2(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Symbol get styleToken => Tokens.h2;
}

/// 三级标题，实例样式按字段覆盖 [Tokens.h3]。
class H3 extends Text {
  const H3(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Symbol get styleToken => Tokens.h3;
}

/// 四级标题，实例样式按字段覆盖 [Tokens.h4]。
class H4 extends Text {
  const H4(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Symbol get styleToken => Tokens.h4;
}

/// 五级标题，实例样式按字段覆盖 [Tokens.h5]。
class H5 extends Text {
  const H5(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Symbol get styleToken => Tokens.h5;
}

/// 六级标题，实例样式按字段覆盖 [Tokens.h6]。
class H6 extends Text {
  const H6(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Symbol get styleToken => Tokens.h6;
}

/// 段落。行高由 [Tokens.p] 指定，字号和颜色沿用正文。
class P extends Text {
  const P(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Symbol get styleToken => Tokens.p;
}

/// 加粗文字。
class B extends Text {
  const B(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Style get style => const Style(fontWeight: .bold).merge(super.style);
}

/// 斜体文字。
class I extends Text {
  const I(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Style get style => const Style(fontStyle: .italic).merge(super.style);
}

/// 带下划线的文字。
class U extends Text {
  const U(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Style get style => const Style(textDecorationLine: .underline).merge(super.style);
}

/// 已删除的文字，默认显示删除线。
class Del extends Text {
  const Del(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Style get style => const Style(textDecorationLine: .lineThrough).merge(super.style);
}

/// 新插入的文字，默认显示下划线。
class Ins extends Text {
  const Ins(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Style get style => const Style(textDecorationLine: .underline).merge(super.style);
}

/// 高亮文字，样式由 [Tokens.mark] 指定。
class Mark extends Text {
  const Mark(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Symbol get styleToken => Tokens.mark;
}

/// 小号文字，样式由 [Tokens.small] 指定。
class Small extends Text {
  const Small(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Symbol get styleToken => Tokens.small;
}

/// 下标，例如化学式中的原子数量。
class Sub extends Text {
  const Sub(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Style get style => const Style(fontSize: 11, transform: .translateY(3)).merge(super.style);
}

/// 上标，例如数学公式中的指数。
class Sup extends Text {
  const Sup(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Style get style => const Style(fontSize: 11, transform: .translateY(-6)).merge(super.style);
}

/// 行内代码，样式由 [Tokens.code] 指定。
class Code extends Text {
  const Code(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Symbol get styleToken => Tokens.code;
}

/// 键盘按键，样式由 [Tokens.kbd] 指定。
class Kbd extends Text {
  const Kbd(super.data, {super.key, super.style, super.event, super.semantics, super.semanticsIdentifier});

  @override
  Symbol get styleToken => Tokens.kbd;
}
