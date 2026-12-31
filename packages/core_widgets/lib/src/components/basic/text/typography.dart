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
