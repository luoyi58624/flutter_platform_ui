import 'package:core_widgets/cores.dart' show RenderDiv, StyleEngin;
import 'package:core_widgets/style.dart' show ResolvedStyle, Style;
import 'package:flutter/widgets.dart';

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
  static const label = TextStyle(inherit: false, fontSize: 13, height: 1.2, color: .new(0xff506077));
  bool selected = false;

  @override
  Widget build(BuildContext context) {
    // #region resolve
    final value = StyleEngin.resolve(context, rule, selected: selected);
    // 这里的声明只有固定逻辑像素；百分比要等到知道可用宽度再换算。
    final flutter = SizedBox(
      width: value.box.width!.pxPart,
      height: value.box.height!.pxPart,
      child: ColoredBox(color: value.box.bgColor!),
    );
    final render = _Bar(value);
    // #endregion resolve

    Widget row(String name, Widget bar) => Row(
      children: [
        SizedBox(width: 80, child: Text(name, style: label)),
        bar,
      ],
    );

    return Center(
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          behavior: .opaque,
          onTap: () => setState(() => selected = !selected),
          child: SizedBox(
            width: 212,
            child: Column(
              mainAxisSize: .min,
              spacing: 12,
              children: [
                Text(selected ? '已选中，点击恢复' : '点击选中', style: label),
                row('Flutter', flutter),
                row('RenderDiv', render),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// #region render
/// 宿主只负责把新一帧交给同一个渲染对象，不解析声明、查找父样式或绑定事件。
class _Bar extends LeafRenderObjectWidget {
  const _Bar(this.value);

  final ResolvedStyle value;

  @override
  RenderDiv createRenderObject(BuildContext context) => .resolved(value);

  @override
  void updateRenderObject(BuildContext context, RenderDiv renderObject) => renderObject.applyStyle(value);
}
// #endregion render
