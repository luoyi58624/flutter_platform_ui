import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 预览只在这个示例窗口内更新，不调用打印机，也不保存用户设置。
class const SelectionSample({super.key}) extends StatefulWidget {
  @override
  State<SelectionSample> createState() => _Selection();
}

class _Selection extends State<SelectionSample> {
  String _format = 'A4';
  String _layout = '纵向';
  String _mode = '彩色';

  @override
  Widget build(BuildContext context) {
    final wide = _layout == '横向';
    final size = _format == 'A4'
        ? 202.0
        : _format == 'A5'
        ? 143.0
        : 189.0;
    final shorter = size * (_format == 'Letter' ? .773 : .707);
    final caption = '$_format · $_layout · $_mode';
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 14,
      children: [
        WinSelectorBar<String>(
          options: const [
            .new(value: '纵向', leading: WinIcon(.document)),
            .new(value: '横向', leading: WinIcon(.panorama)),
          ],
          value: _layout,
          onChanged: (value) => setState(() => _layout = value!),
        ),
        DemoPair(
          Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            spacing: 12,
            children: [
              DemoGroup('纸张大小', [
                WinRadioButtons<String>(
                  options: const [
                    .new(value: 'A4'),
                    .new(value: 'A5'),
                    .new(value: 'Letter'),
                    .new(value: 'A3', disabled: true),
                  ],
                  maxColumns: 2,
                  minColumnWidth: 92,
                  value: _format,
                  onChanged: (value) => setState(() => _format = value!),
                ),
              ]),
              DemoGroup('颜色', [
                WinRadioButtons<String>(
                  options: const [
                    .new(value: '彩色'),
                    .new(value: '灰度'),
                  ],
                  value: _mode,
                  onChanged: (value) => setState(() => _mode = value!),
                ),
              ]),
            ],
          ),
          Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            spacing: 8,
            children: [
              Div(
                style: .new(
                  height: 232,
                  alignment: .center,
                  bgColor: .new(ThemeModeProvider.isDark(context) ? 0xff161616 : 0xffe2e5e9),
                ),
                child: CustomPaint(
                  key: const ValueKey('paper'),
                  size: .new(wide ? size : shorter, wide ? shorter : size),
                  painter: _Report(_mode == '灰度'),
                ),
              ),
              Center(child: DemoLine(caption)),
            ],
          ),
        ),
      ],
    );
  }
}

/// 在实际纸张比例下绘制一页缩略图，不创建几十个布局节点。
class _Report extends CustomPainter {
  const _Report(this.gray);
  final bool gray;

  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint();
    final blue = Color(gray ? 0xff4e4e4e : 0xff1668aa);
    final mint = Color(gray ? 0xff9a9a9a : 0xff00a799);
    void rect(double x, double y, double w, double h, Color color) {
      canvas.drawRect(
        .fromLTWH(x * size.width, y * size.height, w * size.width, h * size.height),
        brush..color = color,
      );
    }

    rect(0, 0, 1, 1, const .new(0xffffffff));
    rect(.1, .09, .48, .033, blue);
    rect(.1, .153, .27, .012, const .new(0xff888888));
    for (final (i, height) in const [.12, .26, .23, .31, .19, .27, .32, .36].indexed) {
      rect(.105 + i * .1, .6 - height, .067, height, i >= 5 ? mint : blue);
    }
    for (var i = 0; i < 5; i++) {
      rect(.1, .685 + i * .05, i == 4 ? .48 : .8, .012, const .new(0xffc6c6c6));
    }
  }

  @override
  bool shouldRepaint(_Report oldDelegate) => gray != oldDelegate.gray;
}
