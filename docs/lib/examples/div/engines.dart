import 'package:core_widgets/cores.dart' show RenderDiv, StyleEngin;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

import '../host.dart' show BoxLabel, InputBox;

/// 不创建 Div，把同一次计算的结果分别交给 Flutter 盒子与 RenderDiv。
class EnginesExample extends StatefulWidget {
  const EnginesExample({super.key});

  @override
  State<EnginesExample> createState() => _EnginesExampleState();
}

class _EnginesExampleState extends State<EnginesExample> {
  // #region rule
  static const rule = Style(
    width: 64,
    height: 10,
    bgColor: .new(0xff5664ad),
    onSelected: .new(width: 128, height: 14, bgColor: .new(0xff087565)),
  );
  // #endregion rule
  static const label = Style(
    fontSize: 13,
    lineHeight: 1.2,
    color: .new(0xff506077),
  );
  // #region engine
  StyleEngin? _engine;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final engine = _engine;
    if (engine == null) {
      _engine = .new(context, rule);
    } else {
      engine.update(context, rule);
    }
  }

  void _toggle() {
    final engine = _engine!;
    // 引擎同步推送到 RenderDiv。这里只为 Flutter 色条、标签和语义重建。
    setState(() => engine.selected = !engine.selected);
  }
  // #endregion engine

  // 这一侧的 Widget 不必跟着选中状态重建。
  late final _render = _Bar(_engine!);

  @override
  Widget build(BuildContext context) {
    // #region resolve
    final engine = _engine!;
    final selected = engine.selected;
    final value = engine.value;
    // 这里的声明只有固定逻辑像素；百分比要等到知道可用宽度再换算。
    final flutter = SizedBox(
      width: value.box.width!.pxPart,
      height: value.box.height!.pxPart,
      child: PhysicalModel(color: value.box.bgColor!),
    );
    // #endregion resolve

    Widget row(String name, Widget bar) => Row(
      children: [
        SizedBox(width: 80, child: BoxLabel(name, style: label)),
        bar,
      ],
    );

    return Center(
      child: InputBox(
        event: .new(onTap: (_) => _toggle()),
        child: SizedBox(
          width: 212,
          child: Column(
            mainAxisSize: .min,
            spacing: 12,
            children: [
              BoxLabel(
                selected ? '已选中，点击恢复' : '点击选中',
                style: label,
                semantics: .new(
                  button: true,
                  selected: selected,
                  onTap: _toggle,
                ),
              ),
              row('Flutter', flutter),
              row('RenderDiv', _render),
            ],
          ),
        ),
      ),
    );
  }
}

// #region render
/// 这个宿主的生命周期内只连接一个引擎，渲染对象本身只接收快照。
class _Bar extends LeafRenderObjectWidget {
  const _Bar(this.engine);

  final StyleEngin engine;

  @override
  RenderDiv createRenderObject(BuildContext context) {
    final box = RenderDiv.resolved(engine.value);
    engine.onChanged = box.applyStyle;
    return box;
  }

  @override
  void didUnmountRenderObject(RenderDiv renderObject) {
    engine.onChanged = null;
  }
}
// #endregion render
