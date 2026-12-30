part of 'index.dart';

/// 经典数值框的上下半键分别描边，边线使用物理像素。
const _classicSteps = core.Style(
  options: ControlSkin.nativeEdges,
  minWidth: 0,
  minHeight: 0,
  padding: .zero,
  bgColor: .new(0xffeeeeee),
  border: .all(borderColor: .new(0xffacacac)),
  borderRadius: .zero,
  gradient: core.LinearGradient(angle: 180, colors: [.new(0xfff0f0f0), .new(0xffe5e5e5)]),
  onHover: .new(
    border: .all(borderColor: .new(0xff7eb4ea)),
    gradient: core.LinearGradient(angle: 180, colors: [.new(0xffebf4fc), .new(0xffddedfc)]),
  ),
  onTap: .new(
    border: .all(borderColor: .new(0xff569de5)),
    gradient: core.LinearGradient(angle: 180, colors: [.new(0xffdaebfc), .new(0xffc5e1fc)]),
  ),
  onDisabled: .new(
    border: .all(borderColor: .new(0xffd9d9d9)),
    gradient: core.LinearGradient(angle: 180, colors: [.new(0xffefefef), .new(0xffefefef)]),
  ),
);

/// 桌面步进键的实心小三角只有 3 或 5 行物理像素，避免缩放空心图标时出现灰边。
class _SpinArrow extends CustomPainter {
  const _SpinArrow(this.up, this.rows, this.color);

  final bool up;
  final int rows;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pixel = size.height / rows;
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    for (var i = 0; i < rows; i++) {
      final y = up ? i : rows - i - 1;
      canvas.drawRect(.fromLTWH((rows - i - 1) * pixel, y * pixel, (2 * i + 1) * pixel, pixel), paint);
    }
  }

  @override
  bool shouldRepaint(_SpinArrow old) => up != old.up || rows != old.rows || color != old.color;
}

extension on ControlSkin {
  core.Style get _win10Steps => classic && !dark
      ? _classicSteps
      : _plainSteps(
          .new(
            fluent
                ? 0x00000000
                : dark
                ? 0xff393939
                : 0xffeeeeee,
          ),
        );
}
