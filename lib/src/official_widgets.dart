library;

import 'package:flutter/widgets.dart' as widgets show Semantics;

export 'package:flutter/widgets.dart'
    hide
        // 同名的声明和绘制类型由 div 模块提供。
        Animation,
        Border,
        BorderSide,
        BorderStyle,
        BoxShadow,
        LinearGradient,
        Semantics,
        TextPainter,
        // 盒模型与对齐
        Container,
        ConstrainedBox,
        ColoredBox,
        DecoratedBox,
        Align,
        AspectRatio,
        // 绘制与裁剪
        Opacity,
        Transform,
        ClipRect,
        ClipRRect,
        ClipOval,
        ClipPath,
        BackdropFilter,
        ImageFiltered,
        ColorFiltered,
        // 文本、图标与图片
        Text,
        RichText,
        DefaultTextStyle,
        Icon,
        IconTheme,
        IconThemeData,
        Image,
        FadeInImage,
        // 事件与交互
        GestureDetector,
        RawGestureDetector,
        MouseRegion,
        Listener,
        KeyboardListener,
        FocusableActionDetector,
        IgnorePointer,
        // 隐式动画
        AnimatedContainer,
        AnimatedPadding,
        AnimatedAlign,
        AnimatedOpacity,
        AnimatedDefaultTextStyle,
        AnimatedScale,
        AnimatedRotation,
        AnimatedSlide,
        AnimatedPhysicalModel,
        // 滚动
        SingleChildScrollView,
        ListView,
        GridView,
        CustomScrollView,
        NestedScrollView,
        SliverList,
        SliverGrid;

/// 仅供内部为原生滚动视口添加语义标记，不作为 Div 的语义声明导出。
typedef FlutterSemantics = widgets.Semantics;
