import 'package:core_widgets/cores.dart' show EventEngin, RenderDiv, StyleEngin;
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/rendering.dart' show PipelineOwner, RenderProxyBox;
import 'package:core_widgets/flutter_widgets.dart';

/// 独立演示：整个 view 都由 EventEngin 分发输入，不在常规示例首页安装此根。
void main() {
  EventEngin.ensureInitialized();
  runApp(
    EventEngin.root(
      child: const Directionality(
        textDirection: .ltr,
        child: PhysicalModel(
          color: .new(0xfff4f6fb),
          child: Center(child: _Toggle(key: ValueKey('manual-toggle'))),
        ),
      ),
    ),
  );
}

/// Flutter 只负责创建宿主、读取环境。一次按压、选中或取消都不需要重新 build。
class _Toggle extends LeafRenderObjectWidget {
  const _Toggle({super.key});

  static const rule = Style(
    width: 180,
    height: 48,
    alignment: .center,
    textAlign: .center,
    color: .new(0xffffffff),
    bgColor: .new(0xff374590),
    borderRadius: .all(.circular(12)),
    onTap: .new(opacity: 0.7),
    onSelected: .new(bgColor: .new(0xff087565)),
  );

  @override
  _RenderToggle createRenderObject(BuildContext context) => .new(StyleEngin(context, rule));

  @override
  void updateRenderObject(BuildContext context, _RenderToggle renderObject) => renderObject.style.update(context, rule);
}

/// 父盒子持有输入和样式，子盒子只画当前帧。由父盒子决定如何连接与解绑。
class _RenderToggle extends RenderProxyBox {
  // #region connect
  _RenderToggle(this.style) : super(RenderDiv.resolved(style.value, child: '点击选中')) {
    style.onChanged = display.applyStyle;
    input = EventEngin(
      this,
      .new(
        onTap: (_) {
          style.selected = !style.selected;
          display.updateContent(style.selected ? '已选中，点击取消' : '点击选中');
        },
      ),
    );
    input.onTapChanged = (pressed) => style.setStates(pressed: pressed);
  }

  final StyleEngin style;
  late final EventEngin input;
  RenderDiv get display => child! as RenderDiv;
  // #endregion connect

  @override
  bool hitTestSelf(Offset position) => input.hitTestSelf(position);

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
    input.onTapChanged = null;
    style.onChanged = null;
    input.dispose();
    final owned = display;
    child = null;
    owned.dispose();
    super.dispose();
  }
}
