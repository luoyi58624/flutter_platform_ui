import 'package:core_widgets/cores.dart' show EventEngin, RenderDiv;
import 'package:core_widgets/style.dart' show ResolvedStyle, Style;
import 'package:core_widgets/event.dart' show Event;
import 'package:flutter/rendering.dart' show PipelineOwner, PaintingContext;
import 'package:core_widgets/flutter_widgets.dart';

/// 独立入口：在其他 binding 创建前初始化，只让这个示例的 view 由引擎接管。
void main() {
  EventEngin.ensureInitialized();
  runApp(
    EventEngin.root(
      child: const Directionality(
        textDirection: .ltr,
        child: PhysicalModel(
          color: Color(0xffffffff),
          child: Center(child: RenderBoxEventDemo()),
        ),
      ),
    ),
  );
}

/// 自绘色块分别统计点击、右键和长按，不需要 Div 或 GestureDetector。
class const RenderBoxEventDemo({super.key}) extends StatefulWidget {
  @override
  State<RenderBoxEventDemo> createState() => _RenderBoxEventDemoState();
}

class _RenderBoxEventDemoState extends State<RenderBoxEventDemo> {
  int _taps = 0;
  int _secondaryTaps = 0;
  int _longPresses = 0;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      _ColorBox(
        key: ValueKey('event-box'),
        event: Event(
          onTap: (_) => setState(() => _taps++),
          onSecondaryTap: (_) => setState(() => _secondaryTaps++),
          onLongPress: (_) => setState(() => _longPresses++),
        ),
      ),
      Wrap(
        alignment: .center,
        spacing: 16,
        runSpacing: 6,
        children: [_Count('点击 $_taps 次'), _Count('右键 $_secondaryTaps 次'), _Count('长按 $_longPresses 次')],
      ),
    ],
  );
}

/// 独立入口不挂 Div 或 Scroll，计数器也直接使用渲染层的单个文字盒。
class const _Count(final String label) extends LeafRenderObjectWidget {
  static final _style = ResolvedStyle(textStyle: Style.toTextStyle(const .new(fontSize: 16, color: .new(0xff17253d))));

  @override
  RenderDiv createRenderObject(BuildContext context) => .resolved(_style, child: label);
  @override
  void updateRenderObject(BuildContext context, RenderDiv renderObject) => renderObject.updateContent(label);
}

class const _ColorBox({super.key, required final Event event}) extends LeafRenderObjectWidget {
  @override
  _RenderColorBox createRenderObject(BuildContext context) => _RenderColorBox(event);

  /// 重建只替换声明，不重建引擎，也不能用 Event 的等值比较跳过新闭包。
  @override
  void updateRenderObject(BuildContext context, _RenderColorBox renderObject) => renderObject.input.event = event;
}

/// 引擎直接绑定当前盒子，不需要覆写 handleEvent。
class _RenderColorBox extends RenderBox {
  _RenderColorBox(Event event) {
    input = EventEngin(this, event);
    input.onTapChanged = (_) => markNeedsPaint();
  }

  late final EventEngin input;

  @override
  void performLayout() => size = constraints.constrain(Size(200, 100));

  @override
  bool hitTestSelf(Offset position) => input.hitTestSelf(position);

  @override
  void paint(PaintingContext context, Offset offset) {
    final color = input.pressVisible ? Color(0xff174fcd) : Color(0xff409eff);
    context.canvas.drawRect(offset & size, Paint()..color = color);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    input.attach();
  }

  @override
  void detach() {
    input.detach();
    super.detach();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }
}
