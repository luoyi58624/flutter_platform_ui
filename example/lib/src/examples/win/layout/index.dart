import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 壁纸覆盖整个屏幕，桌面和窗口共享任务栏上方的工作区。
class Win10Layout extends StatelessWidget {
  const Win10Layout({
    super.key,
    required this.desktop,
    required this.taskbar,
    this.windows = const [],
    this.wallpaper = const AssetImage('assets/desktop.jpg'),
  });

  static const taskbarHeight = 40.0;

  final Widget desktop;
  final Widget taskbar;
  final ImageProvider? wallpaper;

  /// 按从后到前的顺序绘制，可使用 Positioned 放置窗口。
  final List<Widget> windows;

  @override
  Widget build(BuildContext context) => Div(
    style: Style(
      bgColor: const Color(0xff0078d7),
      backgroundImage: wallpaper == null ? null : DecorationImage(image: wallpaper!, fit: BoxFit.cover),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Div(
            style: const Style(clipBehavior: Clip.hardEdge),
            child: Stack(fit: StackFit.expand, children: [desktop, ...windows]),
          ),
        ),
        Div(
          style: const Style(height: taskbarHeight),
          child: taskbar,
        ),
      ],
    ),
  );
}

/// 纵向排满后向右换列。右上角固定的项目在宽度不足时接在普通图标之后。
class Win10DesktopGrid extends StatelessWidget {
  const Win10DesktopGrid({
    super.key,
    required this.children,
    this.trailing = const [],
    this.maxRows,
    this.cellSize = const Size(76, 104),
  }) : assert(maxRows == null || maxRows > 0);

  final List<Widget> children;
  final List<Widget> trailing;
  final int? maxRows;
  final Size cellSize;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final capacity = math.max(1, (constraints.maxHeight / cellSize.height).floor());
      final rows = math.min(capacity, maxRows ?? capacity);
      final columns = (constraints.maxWidth / cellSize.width).floor();
      final anchorRight = (children.length / rows).ceil() + trailing.length <= columns;
      final count = children.length + (anchorRight ? 0 : trailing.length);
      final width = math.max(constraints.maxWidth, (count / rows).ceil() * cellSize.width);
      Widget cell(int index, Widget child) => Positioned(
        left: (index ~/ rows) * cellSize.width,
        top: (index % rows) * cellSize.height,
        width: cellSize.width,
        height: cellSize.height,
        child: Div(
          style: const Style(alignment: Alignment.topCenter),
          child: child,
        ),
      );

      final grid = Stack(
        children: [
          for (var i = 0; i < children.length; i++) cell(i, children[i]),
          for (var i = 0; i < trailing.length; i++)
            cell(anchorRight ? (columns - trailing.length + i) * rows : children.length + i, trailing[i]),
        ],
      );
      if (width <= constraints.maxWidth) return grid;
      return Scroll(
        scrollDirection: Axis.horizontal,
        children: [
          Div(
            style: Style(width: width),
            child: grid,
          ),
        ],
      );
    },
  );
}
