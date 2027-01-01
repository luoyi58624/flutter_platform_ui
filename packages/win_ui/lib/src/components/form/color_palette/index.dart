import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Tooltip;
import 'package:core_widgets/cores.dart' as core show Div, Semantics;
import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/style.dart' as skin show Border, Style;
import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

/// 自动折行的离散颜色选择器。整个色板只有一个 Tab 落点。
/// 方向键按实际列数漫游；Home / End 跳至两端，Enter 或空格确认。
class const WinColorPalette({
  super.key,
  required final Color value,
  required final ValueChanged<Color>? onChanged,
  final List<Color> colors = accents,
  final String Function(Color)? label,
  final int columns = 8,
  final double size = 48,
  final double gap = 2,
  final FocusNode? focusNode,
  final bool autofocus = false,
}) extends StatefulWidget {
  this : assert(columns > 0 && size > 0 && gap >= 0);

  /// Windows 10 设置中的常用强调色，从暖色过渡到冷色和中性色。
  static const accents = <Color>[
    Color(0xffffb900),
    Color(0xffff8c00),
    Color(0xfff7630c),
    Color(0xffca5010),
    Color(0xffda3b01),
    Color(0xffef6950),
    Color(0xffd13438),
    Color(0xffff4343),
    Color(0xffe74856),
    Color(0xffe81123),
    Color(0xffea005e),
    Color(0xffc30052),
    Color(0xffe3008c),
    Color(0xffbf0077),
    Color(0xffc239b3),
    Color(0xff9a0089),
    Color(0xff0078d4),
    Color(0xff0063b1),
    Color(0xff8e8cd8),
    Color(0xff6b69d6),
    Color(0xff8764b8),
    Color(0xff744da9),
    Color(0xffb146c2),
    Color(0xff881798),
    Color(0xff0099bc),
    Color(0xff2d7d9a),
    Color(0xff00b7c3),
    Color(0xff038387),
    Color(0xff00b294),
    Color(0xff018574),
    Color(0xff00cc6a),
    Color(0xff10893e),
    Color(0xff7a7574),
    Color(0xff5d5a58),
    Color(0xff68768a),
    Color(0xff515c6b),
    Color(0xff567c73),
    Color(0xff486860),
    Color(0xff498205),
    Color(0xff107c10),
    Color(0xff767676),
    Color(0xff4c4a48),
    Color(0xff69797e),
    Color(0xff4a5459),
    Color(0xff647c64),
    Color(0xff525e54),
    Color(0xff847545),
    Color(0xff7e735f),
  ];

  /// sRGB 十六进制字符，可选包含最前面的透明度字节。
  static String hex(Color color, {bool alpha = false}) {
    final digits = color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase();
    return '#${digits.substring(alpha ? 0 : 2)}';
  }

  @override
  State<WinColorPalette> createState() => _PaletteState();
}

class _PaletteState extends State<WinColorPalette> {
  FocusNode? _own;
  final _anchor = GlobalKey();
  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode(debugLabel: '颜色选择'));
  // 只在同一份配置内复用普通色块。带定位键的当前项始终单独构建，不放进列表。
  List<Widget?> _idle = const [];
  double? _size;
  int _columnCount = 1;
  int _index = 0;
  bool _keyboard = false;
  bool get enabled => widget.onChanged != null && widget.colors.isNotEmpty;
  int get start => math.max(0, widget.colors.indexOf(widget.value));
  @override
  void initState() {
    super.initState();
    _index = start;
  }

  @override
  void didUpdateWidget(WinColorPalette oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 自定义标签可能捕获外部状态，颜色列表也可能被调用方重新排序。
    _idle = const [];
    if (oldWidget.value != widget.value || _index >= widget.colors.length || !_focus.hasFocus) _index = start;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _idle = const [];
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  void _select(int index, {bool pointer = false}) {
    if (!enabled) return;
    if (pointer) {
      _focus.requestFocus();
      setState(() {
        _keyboard = false;
        _index = index;
      });
    }
    final value = widget.colors[index];
    if (value != widget.value) widget.onChanged!(value);
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent || !enabled) return .ignored;
    final rtl = Directionality.of(context) == .rtl;
    final last = widget.colors.length - 1;
    final key = e.logicalKey;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.numpadEnter) {
      if (e is KeyDownEvent) _select(_index);
      return .handled;
    }
    final next = switch (key) {
      LogicalKeyboardKey.arrowLeft => _index + (rtl ? 1 : -1),
      LogicalKeyboardKey.arrowRight => _index + (rtl ? -1 : 1),
      LogicalKeyboardKey.arrowUp => _index >= _columnCount ? _index - _columnCount : _index,
      LogicalKeyboardKey.arrowDown => _index ~/ _columnCount < last ~/ _columnCount ? _index + _columnCount : _index,
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => last,
      _ => null,
    };
    if (next == null) return .ignored;
    setState(() {
      _keyboard = true;
      _index = next.clamp(0, last);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_focus.hasFocus || _anchor.currentContext == null) return;
      _anchor.currentContext!.findRenderObject()?.showOnScreen();
    });
    return .handled;
  }

  Widget _swatch(ControlSkin theme, int index, double size) {
    final color = widget.colors[index];
    final label = widget.label?.call(color) ?? WinColorPalette.hex(color, alpha: color.a < 1);
    final selected = widget.value == color;
    final active = _keyboard && _focus.hasFocus && _index == index;
    final contrast = color.computeLuminance() > .32 ? const Color(0xff101010) : const Color(0xffffffff);
    void choose() => _select(index, pointer: true);
    return SizedBox.square(
      key: index == _index ? _anchor : null,
      dimension: size,
      child: Tooltip(
        message: label,
        child: core.Div(
          style: skin.Style(
            options: theme.lines,
            width: '100%',
            height: '100%',
            bgColor: color,
            cursor: SystemMouseCursors.basic,
            border: skin.Border.all(
              borderColor: active ? contrast : theme.ink.withValues(alpha: .08),
              borderWidth: active ? 2 : 1,
            ),
            onHover: enabled ? skin.Style(border: skin.Border.all(borderColor: theme.ink, borderWidth: 2)) : null,
            onTap: enabled ? skin.Style(border: skin.Border.all(borderColor: contrast, borderWidth: 3)) : null,
            opacity: enabled ? 1 : .5,
          ),
          event: enabled
              ? Event(
                  onTap: (e) {
                    e.stopPropagation();
                    choose();
                  },
                )
              : null,
          semantics: core.Semantics(
            container: true,
            button: true,
            label: label,
            enabled: enabled,
            selected: selected,
            onTap: enabled ? choose : null,
          ),
          child: !selected
              ? null
              : core.Div(
                  style: .new(alignment: AlignmentDirectional.topEnd.resolve(Directionality.of(context))),
                  child: Padding(
                    padding: EdgeInsets.all(math.min(4, size * .09)),
                    child: WinIcon(.check, color: contrast, size: math.min(15, size * .58)),
                  ),
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.colors.isEmpty) return const SizedBox.shrink();
    final theme = ControlSkin.of(context);
    return Focus(
      focusNode: _focus,
      autofocus: widget.autofocus,
      canRequestFocus: enabled,
      onKeyEvent: _key,
      onFocusChange: (focused) {
        if (!mounted) return;
        setState(() {
          _keyboard = focused && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
          if (!focused) _index = start;
        });
      },
      child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth <= 0) return const SizedBox.shrink();
          final size = math.min(box.maxWidth, widget.size);
          final count = math.min(widget.columns, widget.colors.length);
          if (_size != size || _idle.length != widget.colors.length) {
            _size = size;
            _idle = .filled(widget.colors.length, null);
          }
          _columnCount = box.hasBoundedWidth
              ? ((box.maxWidth + widget.gap) / (size + widget.gap)).floor().clamp(1, count)
              : count;
          return core.Div(
            style: .new(
              alignment: AlignmentDirectional.centerStart.resolve(Directionality.of(context)),
              widthFactor: 1,
              heightFactor: 1,
            ),
            child: SizedBox(
              width: _columnCount * (size + widget.gap) - widget.gap,
              child: Wrap(
                spacing: widget.gap,
                runSpacing: widget.gap,
                children: [
                  for (var i = 0; i < widget.colors.length; i++)
                    if (i == _index) _swatch(theme, i, size) else _idle[i] ??= _swatch(theme, i, size),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
