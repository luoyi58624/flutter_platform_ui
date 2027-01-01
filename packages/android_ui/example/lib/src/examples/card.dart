import 'package:core_widgets/style.dart' show LinearGradient;

import '../widgets/demo_imports.dart';
import '../widgets/loading_builder.dart';
import '../widgets/my_card.dart';

/// 对比四种卡面，点击图片加载，点收藏按钮只更新收藏状态。
class CardExample extends StatefulWidget {
  const CardExample({super.key});

  @override
  State<CardExample> createState() => _CardExampleState();
}

class _CardExampleState extends State<CardExample> {
  bool _saved = false;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      const DemoTitle('外观与收藏'),
      for (final row in const <List<(String, ComponentVariant)>>[
        [('浮起', .base), ('描边', .outline)],
        [('平面', .flat), ('无底色', .text)],
      ])
        Row(
          spacing: 12,
          children: [
            for (final (label, variant) in row)
              Expanded(
                child: Card(
                  style: .new(vars: {Tokens.card: AndroidCardThemeData(variant: variant)}),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Center(heightFactor: 1, child: Div(child: label)),
                  ),
                ),
              ),
          ],
        ),
      MyLoadingBuilder(
        builder: (loading, start) => Card(
          event: .new(onTap: start),
          style: .new(vars: {Tokens.card: AndroidCardThemeData(loading: loading)}),
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [
              const Div(
                style: .new(maxHeight: 220, aspectRatio: 2.3),
                child: CustomPaint(painter: _LakeSunset()),
              ),
              ListTile(
                title: '湖畔日落',
                subtitle: loading ? '正在加载…' : '点击卡片加载图片',
                trailing: StopPropagation(
                  child: IconButton(
                    icon: _saved ? Icons.favorite : Icons.favorite_border,
                    tooltip: _saved ? '取消收藏' : '收藏',
                    onTap: (_) => setState(() => _saved = !_saved),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// 山脊按画幅缩放，太阳保持正圆。
class _LakeSunset extends CustomPainter {
  const _LakeSunset();

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final paint = Paint()
      ..shader = const LinearGradient(
        angle: 180,
        colors: [Color(0xff99ccfa), Color(0xffffeed7), Color(0xffb1d9ef), Color(0xff719ddc)],
        stops: [0, .66, .67, 1],
      ).createShader(bounds);
    canvas.drawRect(bounds, paint);
    paint.shader = null;
    canvas.drawCircle(
      Offset(size.width * .7, size.height * .36),
      size.height * .17,
      paint..color = const Color(0xfffffbeb),
    );

    canvas.save();
    canvas.scale(size.width / 320, size.height / 140);
    canvas.drawPath(
      Path()
        ..moveTo(0, 75)
        ..cubicTo(48, 95, 75, 52, 125, 59)
        ..cubicTo(205, 74, 190, 61, 238, 48)
        ..cubicTo(265, 40, 279, 68, 320, 76)
        ..lineTo(320, 94)
        ..lineTo(0, 94)
        ..close(),
      paint..color = const Color(0xff80a8df),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 92)
        ..cubicTo(42, 96, 58, 70, 96, 72)
        ..cubicTo(121, 73, 126, 62, 154, 84)
        ..quadraticBezierTo(176, 100, 210, 108)
        ..lineTo(0, 108)
        ..close(),
      paint..color = const Color(0xff4469b5),
    );
    paint
      ..color = const Color(0xffffefd4)
      ..strokeCap = .round
      ..strokeWidth = 1.4;
    canvas.drawLine(const Offset(207, 99), const Offset(238, 99), paint);
    canvas.drawLine(const Offset(215, 104), const Offset(232, 104), paint);
    canvas.drawLine(const Offset(212, 110), const Offset(222, 110), paint);
    canvas.drawPath(
      Path()
        ..moveTo(0, 100)
        ..cubicTo(56, 124, 82, 92, 174, 140)
        ..lineTo(0, 140)
        ..close()
        ..moveTo(194, 140)
        ..cubicTo(260, 97, 274, 121, 320, 91)
        ..lineTo(320, 140)
        ..close(),
      paint..color = const Color(0xff233f7a),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LakeSunset oldDelegate) => false;
}
