part of 'index.dart';

/// 静态海岸和运动层分开；调速时只刷新道路标线和自行车的姿态。
class _CoastScene extends StatelessWidget {
  const _CoastScene({required this.theme, required this.turns});

  final _RideTheme theme;
  final ValueNotifier<double> turns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, constraints) {
      final width = constraints.maxWidth;
      final height = (width * .65 + 52).clamp(214.0, 354.0);
      final road = height * .84;
      final rigExtent = math.min(width * .99, height * 1.19);
      final scale = rigExtent / _BikeRig.extent;
      final dark = theme == .night;
      final horizon = width * 220 / 960;
      final sunSize = (width * .19).clamp(52.0, 142.0);

      return Div(
        key: const .new('pelican-scene'),
        semantics: .new(image: true, label: dark ? '夜色海岸上的骑车鹈鹕' : '白昼海岸上的骑车鹈鹕'),
        style: .new(
          height: height,
          borderRadius: .circular(22),
          clipBehavior: .antiAlias,
          gradient: LinearGradient(
            angle: 164,
            colors: dark ? [.new(0xff192744), .new(0xff636589)] : [.new(0xffafe1de), .new(0xfffff0c7)],
          ),
        ),
        child: Stack(
          clipBehavior: .none,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: Stack(
                  clipBehavior: .none,
                  children: [
                    Positioned(
                      left: width * .72 - sunSize / 2,
                      top: height * .06,
                      width: sunSize,
                      height: sunSize,
                      child: Icon.svg(dark ? _RideArt.moon : _RideArt.sun, size: sunSize),
                    ),
                    _atmosphere(width, height, dark),
                    Positioned(
                      left: 0,
                      width: width,
                      top: road - horizon,
                      height: horizon,
                      child: Icon.svg(dark ? _RideArt.coastNight : _RideArt.coastDay, size: width),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: road - 1,
                      bottom: 0,
                      child: Div(style: .new(bgColor: dark ? .new(0xff28374b) : .new(0xff34565c))),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: road - 1,
                      height: 2,
                      child: Div(style: .new(bgColor: dark ? .new(0xffb4987a) : .new(0xfffcdf9e))),
                    ),
                    Positioned(
                      left: (width - rigExtent * .79) / 2,
                      top: road - 3 * scale,
                      width: rigExtent * .79,
                      height: 11 * scale,
                      child: Div(
                        style: .new(bgColor: const .new(0x50203941), borderRadius: .circular(36)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: RepaintBoundary(
                child: ValueListenableBuilder(
                  valueListenable: turns,
                  builder: (_, turns, _) => Stack(
                    clipBehavior: .none,
                    children: [
                      ..._laneMarks(width, road + (height - road) * .57, scale, turns, dark),
                      Positioned(
                        left: (width - rigExtent) / 2,
                        top: road - _BikeRig.groundY * scale,
                        width: rigExtent,
                        height: rigExtent,
                        child: FittedBox(
                          fit: .contain,
                          child: _BikeRig(turns: turns, night: dark),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 12,
              child: Div(
                style: .new(
                  padding: const .symmetric(horizontal: 8, vertical: 5),
                  borderRadius: .circular(7),
                  bgColor: dark ? const .new(0xcc27334d) : const .new(0xcafff8df),
                  color: dark ? const .new(0xffffe8b6) : const .new(0xff27484b),
                  fontSize: 10,
                  letterSpacing: .8,
                  fontWeight: .w800,
                ),
                child: '海岸线 / 01',
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _atmosphere(double width, double height, bool dark) {
    final extent = (width * .19).clamp(50.0, 164.0);
    return Positioned(
      left: width * .17,
      top: height * .19,
      width: extent,
      height: extent * (dark ? 74 : 44) / 144,
      child: Icon.svg(dark ? _RideArt.stars : _RideArt.clouds, size: extent),
    );
  }

  /// 以轮周长换算地面位移；轮子顺时针滚动时，路标等速向左经过。
  Iterable<Widget> _laneMarks(double width, double y, double scale, double turns, bool dark) sync* {
    if (scale <= 0) return;
    final spacing = 124 * scale;
    final travel = (turns * _BikeRig.wheelRatio * 2 * math.pi * _BikeRig.wheelRadius * scale) % spacing;
    for (var x = -travel; x < width; x += spacing) {
      yield Positioned(
        left: x,
        top: y,
        width: 48 * scale,
        height: 2.6,
        child: Div(
          style: .new(bgColor: dark ? const .new(0xffc6b78d) : const .new(0xffe9d9a3), borderRadius: .circular(2)),
        ),
      );
    }
  }
}

/// 固定画布里的机械层。FittedBox 只缩放整组图层，不参与关节计算。
class _BikeRig extends StatelessWidget {
  const _BikeRig({required this.turns, required this.night});

  static const extent = 400.0;
  static const wheelRadius = 51.0;
  static const wheelRatio = 1.65;
  static const groundY = 261 + wheelRadius;
  static const _wheelIcon = Icon.svg(_RideArt.wheel, size: wheelRadius * 2);
  static const Offset _rearHub = .new(88, 261);
  static const Offset _frontHub = .new(305, 261);
  static const Offset _crank = .new(174, 261);
  static const _arm = 23.0;

  final double turns;
  final bool night;

  @override
  Widget build(BuildContext context) {
    final phase = turns % 1 * 2 * math.pi + .82;
    final wheel = turns * wheelRatio % 1 * 2 * math.pi;
    final nearPedal = _pin(phase);
    final farPedal = _pin(phase + math.pi);
    return SizedBox.square(
      dimension: extent,
      child: Stack(
        clipBehavior: .none,
        children: [
          if (night)
            const Positioned(
              left: 299,
              top: 181,
              width: 100,
              height: 60,
              child: Icon.svg(_RideArt.headlight, size: 100),
            ),
          _rotor(_rearHub, wheelRadius * 2, wheel, _wheelIcon, key: const .new('pelican-rear-wheel')),
          _rotor(_frontHub, wheelRadius * 2, wheel + .29, _wheelIcon),
          ..._leg(const .new(145, 170), farPedal, far: true),
          _bar(_crank, farPedal, const .new(0xff2a434b), 5),
          const Positioned.fill(child: Icon.svg(_RideArt.frame, size: extent)),
          _rotor(_crank, 48, phase, const Icon.svg(_RideArt.sprocket, size: 48)),
          _bar(_crank, nearPedal, const .new(0xff344650), 7),
          _bar(_crank, nearPedal, const .new(0xffe5b77e), 3),
          ..._leg(const .new(156, 171), nearPedal, far: false),
          const Positioned.fill(child: Icon.svg(_RideArt.pelican, size: extent)),
        ],
      ),
    );
  }

  Offset _pin(double angle) => _crank + Offset(math.cos(angle), math.sin(angle)) * _arm;

  /// 由脚踏反求膝盖，保持两段腿长不变。膝盖取朝向车头的一侧交点。
  Iterable<Widget> _leg(Offset hip, Offset pedal, {required bool far}) sync* {
    const thigh = 62.0;
    const shin = 60.0;
    final ankle = pedal - const .new(6, 6);
    final axis = ankle - hip;
    final length = axis.distance;
    final along = (thigh * thigh - shin * shin + length * length) / (2 * length);
    final rise = math.sqrt(math.max(0.0, thigh * thigh - along * along));
    final normal = Offset(axis.dy, -axis.dx) / length;
    final knee = hip + axis / length * along + normal * rise;
    final shade = far ? const Color(0xffc88055) : const Color(0xffeda162);
    const edge = Color(0xff344650);
    yield _bar(hip, knee, edge, 9);
    yield _bar(knee, ankle, edge, 8);
    yield _bar(hip, knee, shade, 5.8);
    yield _bar(knee, ankle, shade, 4.8);
    yield Positioned(
      left: pedal.dx - 9,
      top: pedal.dy + 1,
      width: 22,
      height: 5,
      child: const Div(
        style: .new(bgColor: edge, borderRadius: .all(.circular(2))),
      ),
    );
    yield Positioned(
      key: far ? null : const .new('pelican-foot'),
      left: pedal.dx - 12,
      top: pedal.dy - 9,
      width: 28,
      height: 12,
      child: Div(
        style: .new(
          bgColor: shade,
          borderRadius: const .only(
            topLeft: .circular(9),
            topRight: .circular(5),
            bottomRight: .circular(8),
            bottomLeft: .circular(5),
          ),
          border: const .all(borderColor: edge, borderWidth: 2.2),
        ),
      ),
    );
  }

  Widget _rotor(Offset hub, double size, double angle, Widget child, {Key? key}) => Positioned(
    left: hub.dx - size / 2,
    top: hub.dy - size / 2,
    width: size,
    height: size,
    child: Div(
      key: key,
      style: .new(transform: .rotate(angle), transformOrigin: .center),
      child: child,
    ),
  );

  /// 宽度为关节间距的圆头条，绕中心旋转后刚好连接两个点。
  Widget _bar(Offset a, Offset b, Color color, double thickness) {
    final v = b - a;
    final center = (a + b) / 2;
    final width = v.distance + thickness;
    return Positioned(
      left: center.dx - width / 2,
      top: center.dy - thickness / 2,
      width: width,
      height: thickness,
      child: Div(
        style: .new(
          bgColor: color,
          borderRadius: .circular(thickness / 2),
          transformOrigin: .center,
          transform: .rotate(math.atan2(v.dy, v.dx)),
        ),
      ),
    );
  }
}
