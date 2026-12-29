import 'package:core_widgets/base_widgets.dart' show Button, Watermark;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

/// A watermark over interactive content.
class const BaseWatermarkExample({super.key}) extends StatefulWidget {
  @override
  State<BaseWatermarkExample> createState() => _BaseWatermarkExampleState();
}

class _BaseWatermarkExampleState extends State<BaseWatermarkExample> {
  bool draft = true;

  @override
  Widget build(BuildContext context) => Watermark(
    content: draft ? const ['SAMPLE', 'Internal'] : 'PUBLIC',
    rotate: draft ? -22 : 0,
    gap: const .new(32, 26),
    color: const .new(0x30074270),
    fontSize: 13,
    child: Div(
      style: .new(
        width: 342,
        height: 170,
        borderRadius: .circular(12),
        bgColor: const .new(0xffedf3fa),
        color: const .new(0xff23426a),
        alignment: .center,
      ),
      child: Button(
        style: const .new(padding: .all(14), bgColor: .new(0xffffffff)),
        onTap: (_) => setState(() => draft = !draft),
        child: draft ? 'Publish' : 'Back to draft',
      ),
    ),
  );
}
