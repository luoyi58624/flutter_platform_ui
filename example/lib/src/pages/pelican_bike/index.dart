import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Button, Slider, SliderState, SliderThemeData, Tokens;
import 'package:core_widgets/cores.dart' show Div, Icon, Positioned, Stack;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/scheduler.dart' show Ticker;

part 'art.dart';
part 'scene.dart';

/// 骑行插画与控制台：用 Div 样式、内联 SVG 和同一份运动进度驱动整个场景。
class PelicanBikePage extends StatefulWidget {
  const PelicanBikePage({super.key});

  @override
  State<PelicanBikePage> createState() => _PelicanBikePageState();
}

class _PelicanBikePageState extends State<PelicanBikePage> with SingleTickerProviderStateMixin {
  static const _cruiseRpm = 66;
  static const _minSpeed = .5;
  static const _maxSpeed = 2.0;

  final _turns = ValueNotifier(0.0);
  late final Ticker _ticker;
  Duration? _previousTick;
  bool? _reduceMotion;
  bool _playing = false;
  double _speed = 1;
  _RideTheme _theme = .day;

  _RidePalette get _palette => _theme == .night ? _RidePalette.night : _RidePalette.day;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    // 仅初次进入自动开始；开启减少动态效果时停下，仍允许用户主动播放。
    if (_reduceMotion == null && !reduce) _play(true);
    if (_reduceMotion == false && reduce) _play(false);
    _reduceMotion = reduce;
  }

  void _play(bool value) {
    if (_playing == value) return;
    _playing = value;
    _previousTick = null;
    if (value) {
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  /// 积分而不是用总时长乘倍率：调速、暂停、切换场景都不会跳到另一个踏板角度。
  void _tick(Duration elapsed) {
    final previous = _previousTick;
    _previousTick = elapsed;
    if (previous == null) return;
    final seconds = (elapsed - previous).inMicroseconds / Duration.microsecondsPerSecond;
    // 路由被遮挡或窗口挂起后，不补播不可见期间的运动。
    _turns.value += math.min(seconds, .1) * _speed * _cruiseRpm / 60;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _turns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = _palette;
    return Div(
      style: .new(bgColor: palette.canvas, color: palette.ink),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 700;
            final width = math.min(960.0, math.max(0.0, constraints.maxWidth - (wide ? 56 : 28)));
            final content = Center(
              child: SizedBox(
                width: width,
                child: Padding(
                  padding: .fromLTRB(0, wide ? 18 : 10, 0, 24),
                  child: Column(
                    crossAxisAlignment: .stretch,
                    children: [
                      _navigation(context),
                      SizedBox(height: wide ? 16 : 10),
                      _heading(wide),
                      SizedBox(height: wide ? 18 : 12),
                      _CoastScene(theme: _theme, turns: _turns),
                      const SizedBox(height: 12),
                      _console(wide),
                    ],
                  ),
                ),
              ),
            );
            return Scrollable(
              viewportBuilder: (_, offset) => Viewport(
                offset: offset,
                slivers: [SliverToBoxAdapter(child: content)],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _navigation(BuildContext context) => Row(
    mainAxisAlignment: .spaceBetween,
    spacing: 8,
    children: [
      _action(key: const .new('back'), label: '示例目录', svg: _RideArt.back, onTap: () => Navigator.of(context).pop()),
      Flexible(
        child: _label('PELICAN  /  COASTAL CLUB', size: 10, weight: .w700, tracking: 1.6, color: _palette.muted),
      ),
    ],
  );

  Widget _heading(bool wide) => Column(
    crossAxisAlignment: .stretch,
    spacing: 4,
    children: [
      Wrap(
        alignment: .spaceBetween,
        crossAxisAlignment: .center,
        spacing: 8,
        runSpacing: 6,
        children: [
          _label('鹈鹕骑车', size: wide ? 38 : 30, weight: .w800, header: true),
          Div(
            style: .new(
              padding: const .all(3),
              borderRadius: .circular(15),
              bgColor: _palette.panel,
              border: .all(borderColor: _palette.line),
            ),
            child: Row(
              mainAxisSize: .min,
              spacing: 2,
              children: [
                for (final theme in _RideTheme.values)
                  _action(
                    key: .new('pelican-${theme.name}'),
                    label: theme.label,
                    svg: theme.svg,
                    selected: _theme == theme,
                    compact: true,
                    semanticLabel: _theme == theme ? '${theme.label}（当前场景）' : '切换到${theme.label}',
                    onTap: () => setState(() => _theme = theme),
                  ),
              ],
            ),
          ),
        ],
      ),
      _label('沿着海岸骑一圈，按你的节奏踩踏。', size: 13, color: _palette.muted),
    ],
  );

  Widget _console(bool wide) => Div(
    style: .new(
      padding: .all(wide ? 18 : 12),
      borderRadius: .circular(20),
      bgColor: _palette.panel,
      border: .all(borderColor: _palette.line),
    ),
    child: wide
        ? Row(
            spacing: 22,
            children: [
              Expanded(flex: 4, child: _playback()),
              Div(style: .new(width: 1, height: 66, bgColor: _palette.line)),
              Expanded(flex: 5, child: _speedControl()),
            ],
          )
        : Column(
            crossAxisAlignment: .stretch,
            spacing: 8,
            children: [
              _playback(),
              Div(
                style: .new(height: 1, width: '100%', bgColor: _palette.line),
              ),
              _speedControl(),
            ],
          ),
  );

  Widget _playback() => Column(
    crossAxisAlignment: .stretch,
    spacing: 8,
    children: [
      Row(
        mainAxisAlignment: .spaceBetween,
        children: [
          Div(
            style: .new(
              bgColor: _palette.soft,
              padding: const .symmetric(horizontal: 8, vertical: 4),
              borderRadius: .circular(8),
            ),
            child: Row(
              mainAxisSize: .min,
              spacing: 6,
              children: [
                Div(
                  style: .new(
                    width: 7,
                    height: 7,
                    bgColor: _playing ? _palette.accent : _palette.muted,
                    borderRadius: .circular(4),
                  ),
                ),
                _label(_playing ? '骑行中' : '已暂停', size: 11, weight: .w700, color: _palette.accent),
              ],
            ),
          ),
          _label('踏频 ${_playing ? (_speed * _cruiseRpm).round() : 0} RPM', size: 12, color: _palette.muted),
        ],
      ),
      Row(
        spacing: 8,
        children: [
          Expanded(
            child: _action(
              key: const .new('pelican-play'),
              label: _playing ? '暂停骑行' : '开始骑行',
              svg: _playing ? _RideArt.pause : _RideArt.play,
              primary: true,
              onTap: () => setState(() => _play(!_playing)),
            ),
          ),
          _action(key: const .new('pelican-reset'), label: '回到起点', svg: _RideArt.reset, onTap: () => _turns.value = 0),
        ],
      ),
    ],
  );

  Widget _speedControl() => Column(
    crossAxisAlignment: .stretch,
    children: [
      Row(
        mainAxisAlignment: .spaceBetween,
        children: [
          _label('骑行速度', size: 13, weight: .w700),
          _label('${_speed.toStringAsFixed(1)}×', size: 17, weight: .w800, color: _palette.accent),
        ],
      ),
      Slider<double>(
        key: const .new('pelican-speed'),
        value: _speed,
        min: _minSpeed,
        max: _maxSpeed,
        step: .1,
        valueLabelDisplay: .off,
        valueLabelFormat: (speed, _) => '${speed.toStringAsFixed(1)} 倍速',
        style: .new(
          vars: {Tokens.slider: SliderThemeData(trackHeight: 6, thumbSize: .square(20), builder: _sliderStyle)},
        ),
        onChanged: (speed) => setState(() => _speed = speed),
      ),
      Row(
        mainAxisAlignment: .spaceBetween,
        children: [
          _label('0.5× 慢骑', size: 11, color: _palette.muted),
          _label('2.0× 快骑', size: 11, color: _palette.muted),
        ],
      ),
    ],
  );

  SliderStyle _sliderStyle(BuildContext context, SliderState state) {
    final palette = _palette;
    Div bar(Color c) => Div(
      style: .new(bgColor: c, borderRadius: .circular(4)),
    );
    return .new(
      style: .new(cursor: SystemMouseCursors.click),
      rail: bar(palette.line),
      fill: bar(palette.accent),
      thumbBuilder: (_, index) => Div(
        style: .new(
          bgColor: palette.panel,
          borderRadius: .circular(10),
          border: .all(borderColor: palette.accent, borderWidth: 4),
          outline: state.isThumbFocused(index) ? .new(outlineColor: palette.accent, outlineWidth: 2) : null,
        ),
      ),
    );
  }

  Widget _action({
    Key? key,
    required String label,
    required String svg,
    required VoidCallback onTap,
    String? semanticLabel,
    bool primary = false,
    bool selected = false,
    bool compact = false,
  }) {
    final palette = _palette;
    final fg = primary ? palette.onAccent : (selected ? palette.accent : palette.ink);
    return Button(
      key: key,
      semanticLabel: semanticLabel ?? label,
      onTap: (_) => onTap(),
      style: .new(
        minHeight: compact ? 38 : 44,
        padding: .symmetric(horizontal: compact ? 8 : 10),
        bgColor: primary ? palette.accent : (selected ? palette.soft : palette.panel),
        borderRadius: .circular(compact ? 10 : 12),
        border: .all(borderColor: selected ? palette.accent : (compact || primary ? .new(0) : palette.line)),
        cursor: SystemMouseCursors.click,
        onHover: .new(opacity: .82),
        onTap: .new(opacity: .68),
        onFocusVisible: .new(outline: .new(outlineColor: palette.accent, outlineWidth: 2, outlineOffset: 1)),
      ),
      child: Row(
        mainAxisSize: .min,
        mainAxisAlignment: .center,
        spacing: 5,
        children: [
          Icon.svg(svg, size: compact ? 14 : 17, color: fg),
          Flexible(
            child: _label(label, size: compact ? 12 : 13, weight: .w700, color: fg),
          ),
        ],
      ),
    );
  }

  Widget _label(
    String text, {
    required double size,
    Color? color,
    FontWeight? weight,
    double? tracking,
    bool header = false,
  }) => Div(
    style: .new(fontSize: size, color: color ?? _palette.ink, fontWeight: weight, letterSpacing: tracking),
    semantics: header ? const .new(header: true) : null,
    child: text,
  );
}

enum _RideTheme {
  day('白昼', _RideArt.sunSmall),
  night('夜骑', _RideArt.moonSmall);

  const _RideTheme(this.label, this.svg);

  final String label;
  final String svg;
}

/// 场景切换时同步改变控制台对比度，不依赖全局应用主题。
class _RidePalette {
  const _RidePalette({
    required this.canvas,
    required this.panel,
    required this.ink,
    required this.muted,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.soft,
  });

  static const day = _RidePalette(
    canvas: .new(0xfff5f7ee),
    panel: .new(0xfffffff8),
    ink: .new(0xff183940),
    muted: .new(0xff4c6869),
    line: .new(0xffd9e4db),
    accent: .new(0xff166651),
    onAccent: .new(0xffffffff),
    soft: .new(0xffe4f1e7),
  );
  static const night = _RidePalette(
    canvas: .new(0xff151d30),
    panel: .new(0xff212d43),
    ink: .new(0xfff1f4eb),
    muted: .new(0xffb5c4d0),
    line: .new(0xff43546a),
    accent: .new(0xffa7e8ce),
    onAccent: .new(0xff173831),
    soft: .new(0xff2a494d),
  );

  final Color canvas, panel, ink, muted, line, accent, onAccent, soft;
}
