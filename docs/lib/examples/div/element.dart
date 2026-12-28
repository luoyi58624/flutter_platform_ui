import 'package:core_widgets/cores.dart' show Div;
import 'package:flutter/widgets.dart';

/// 点击改变声明。只有数值标签需要逐帧读取节点，外层不监听动画。
class ElementExample extends StatefulWidget {
  const ElementExample({super.key});

  @override
  State<ElementExample> createState() => _ElementExampleState();
}

class _ElementExampleState extends State<ElementExample> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) => Center(
    child: Div(
      selected: expanded,
      style: .new(
        width: 144,
        height: 48,
        alignment: .center,
        borderRadius: .circular(12),
        bgColor: const .new(0xff2454a6),
        onSelected: const .new(width: 216, bgColor: .new(0xff087568)),
        transition: const [
          .field(.width, .new(milliseconds: 600), Curves.linear),
        ],
      ),
      event: .new(onTap: (_) => setState(() => expanded = !expanded)),
      // #region read
      child: Builder(
        builder: (context) {
          // 这里的 context 在 Div 下面，取得的是这一条色带的节点。
          final node = Div.of(context).element;
          return ListenableBuilder(
            listenable: node.styleChanges,
            builder: (context, _) {
              // 示例只使用固定像素宽度。百分比和 auto 要等布局后读 boxSize。
              final current = node.currentStyle.box.width!.pxPart.round();
              final target = node.targetStyle.box.width!.pxPart.round();
              return Text(
                '$current → $target',
                style: const .new(
                  inherit: false,
                  fontSize: 14,
                  color: .new(0xffffffff),
                ),
              );
            },
          );
        },
      ),
      // #endregion read
    ),
  );
}
