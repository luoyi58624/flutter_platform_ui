/// @docImport '../../cores/div/style/engin/engin.dart';
///
/// [Style](style.dart) 是输入，[ResolvedStyle](resolved.dart) 是输出。
/// 样式引擎：[StyleEngin]。从 [StyleEngin.evaluate] 看两者如何转换。
library;

export 'box_shadow.dart' show BoxShadow;
export 'style.dart'
    show
        Animation,
        AnimationDirection,
        AnimationFillMode,
        Border,
        BorderAlign,
        BorderSide,
        BorderStyle,
        Clipper,
        Filter,
        LinearGradient,
        Outline,
        PointerEvents,
        Style,
        StyleOptions,
        TextOptions,
        Transform,
        Transition,
        TransitionField,
        UserSelect;
export 'dimension.dart' show Dimension, LengthKind;
export 'resolved.dart' show ResolvedBox, ResolvedStyle, InheritedBox;
