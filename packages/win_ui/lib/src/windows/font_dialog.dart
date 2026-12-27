import 'package:core_widgets/base_widgets.dart' show SelectOption;
import 'package:core_widgets/cores.dart' show Div, Positioned, Stack, Text;
import 'package:core_widgets/flutter_widgets.dart';

import '../controls/button.dart';
import '../controls/color_palette.dart';
import '../controls/combo_box.dart';
import '../controls/group_box.dart';
import '../controls/list_box.dart';
import '../controls/skin.dart';
import '../controls/text_format.dart';
import '../controls/toggle.dart';
import 'dialog.dart';

/// Windows 字体选择对话框。字号以磅或中文字号输入，返回的 [WinTextFormat.size] 为逻辑像素。
abstract final class WinFontDialog {
  /// 常用桌面字体。只作为候选，不扫描设备；有嵌入字体的应用可直接传入自己的列表。
  static const families = <String>[
    'Arial',
    'Calibri',
    'Cambria',
    'Consolas',
    'Courier New',
    'Georgia',
    'Microsoft YaHei UI',
    'Microsoft YaHei',
    'Segoe UI',
    'SimHei',
    'SimSun',
    'Tahoma',
    'Times New Roman',
    'Verdana',
    '仿宋',
    '宋体',
    '楷体',
    '黑体',
  ];

  /// 仅按“确定”、在合法输入框中回车或双击有效候选时返回新格式。Esc 和取消返回 null。
  /// [fontFamilies] 不包含当前字体时，会将其补入列表。字符集选项只改变预览文字。
  static Future<WinTextFormat?> show(
    BuildContext context, {
    WinTextFormat initial = const .new(),
    String title = '字体',
    List<String> fontFamilies = families,
  }) {
    final choices = <String>{
      for (final name in fontFamilies)
        if (name.trim().isNotEmpty) name.trim(),
      if (initial.family case final name? when name.trim().isNotEmpty) name.trim(),
    };
    if (choices.isEmpty) throw ArgumentError.value(fontFamilies, 'fontFamilies', '字体列表不能为空');
    return WinDialog.show<WinTextFormat>(
      context,
      widthBuilder: (context) => ControlSkin.of(context).classic ? _DialogUnits.of(context).x(287) + 2 : 560,
      builder: (_) => _FontDialog(title, initial, choices.toList(growable: false)),
    );
  }
}

/// 经典对话框横向每 4 个单位对应字母表平均字宽，纵向每 8 个单位对应一行字高。
/// 按系统字体测得的整数度量分别换算边界，不把 96 DPI 的控件间距直接乘缩放倍数。
class _DialogUnits(final double dpi, final int width, final int height) {
  factory _DialogUnits.of(BuildContext context) {
    final scale = MediaQuery.devicePixelRatioOf(context);
    final (x, y) = switch (scale) {
      1 => (7, 17),
      1.25 => (9, 20),
      1.5 => (11, 24),
      1.75 => (13, 28),
      2 => (14, 31),
      _ => ((7.3 * scale).round().clamp(1, 1000), (16 * scale).round().clamp(1, 2000)),
    };
    return .new(scale, x, y);
  }

  double x(int n) => (n * width / 4).round() / dpi;
  double y(int n) => (n * height / 8).round() / dpi;
  double get editHeight => y(10) + (dpi < 1.5 ? 3 / dpi : 0);
}

class const _FontDialog(final String title, final WinTextFormat initial, final List<String> names)
    extends StatefulWidget {
  @override
  State<_FontDialog> createState() => _FontState();
}

class _FontState extends State<_FontDialog> {
  static const _points = <String, double>{
    '初号': 42,
    '小初': 36,
    '一号': 26,
    '小一': 24,
    '二号': 22,
    '小二': 18,
    '三号': 16,
    '小三': 15,
    '四号': 14,
    '小四': 12,
    '五号': 10.5,
    '小五': 9,
    '六号': 7.5,
    '小六': 6.5,
    '七号': 5.5,
    '八号': 5,
  };
  static const _examples = <String, String>{'中文 GB2312': '微软中文软件', '西欧': 'AaBbYyZz', '日文': 'あア亜 宇宙'};
  static const _colors = <int, String>{
    0xff000000: '黑色',
    0xff800000: '褐红色',
    0xff008000: '绿色',
    0xff808000: '橄榄色',
    0xff000080: '藏青色',
    0xff800080: '紫色',
    0xff008080: '青色',
    0xff808080: '灰色',
    0xffff0000: '红色',
    0xff0000ff: '蓝色',
    0xffffffff: '白色',
  };
  static const _styles = ['细体', '常规', '粗体', '细体 倾斜', '倾斜', '粗偏斜体'];
  static const _weights = <FontWeight>[.w300, .w400, .w700];
  static final _sizes = <SelectOption<String>>[
    for (final n in [8, 9, 10, 11, 12, 14, 16, 18, 20, 22, 24, 26, 28, 36, 48, 72]) .new(value: '$n'),
    for (final n in _points.keys) .new(value: n),
  ];
  static final _faces = <SelectOption<String>>[
    for (var i = 0; i < _styles.length; i++)
      .new(
        value: _styles[i],
        label: Text(
          _styles[i],
          style: .new(
            fontWeight: _weights[i % 3],
            fontStyle: i >= 3 ? .italic : .normal,
            maxLines: 1,
            textOverflow: .ellipsis,
          ),
        ),
      ),
  ];

  late final _fontNames = <SelectOption<String>>[
    for (final name in widget.names)
      .new(
        value: name,
        label: Text(
          name,
          style: .new(fontFamily: name, maxLines: 1, textOverflow: .ellipsis),
        ),
      ),
  ];
  late String _family =
      widget.initial.family ??
      (widget.names.contains('Microsoft YaHei UI') ? 'Microsoft YaHei UI' : widget.names.first);
  late String _face = _styles[_weights.indexOf(widget.initial.weight ?? .w400) + (widget.initial.italic ? 3 : 0)];
  late String _size = _sizeLabel((widget.initial.size ?? 16) * .75);
  late Color? _ink = widget.initial.color;
  late bool _strike = widget.initial.strikeThrough;
  late bool _underline = widget.initial.underline;
  String _script = _examples.keys.first;
  final _focus = List.generate(3, (_) => FocusNode());

  @override
  void dispose() {
    for (final focus in _focus) {
      focus.dispose();
    }
    super.dispose();
  }

  static String _sizeLabel(double points) {
    for (final item in _points.entries) {
      if ((item.value - points).abs() < .001) return item.key;
    }
    return points == points.round() ? points.round().toString() : points.toStringAsFixed(2);
  }

  String? get _name {
    final value = _family.trim().toLowerCase();
    return widget.names.where((name) => name.toLowerCase() == value).firstOrNull;
  }

  double? get _pt {
    final raw = _size.trim();
    final n = _points[raw] ?? double.tryParse(raw);
    return n != null && n >= 1 && n <= 144 ? n : null;
  }

  WinTextFormat? get _format {
    final face = _styles.indexOf(_face), family = _name, pt = _pt;
    if (family == null || face < 0 || pt == null) return null;
    return .new(
      family: family,
      size: pt / .75,
      color: _ink,
      bold: face % 3 == 2,
      light: face % 3 == 0,
      italic: face >= 3,
      underline: _underline,
      strikeThrough: _strike,
    );
  }

  void _accept() {
    final value = _format;
    if (value != null && ModalRoute.isCurrentOf(context) == true) Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final d = _DialogUnits.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final paper = skin.contrast ? skin.paper : Color(skin.dark ? 0xff202020 : 0xfff0f0f0);
    final format = _format;
    final regular = skin.classic && scale <= 1.01;
    final ok = WinButton(
      disabled: format == null,
      onTap: (_) => _accept(),
      child: '确定',
      style: regular
          ? .new(
              height: d.y(14),
              minWidth: 0,
              width: d.x(45),
              padding: .zero,
              border: format == null ? null : .all(borderWidth: 2, borderColor: skin.hotEdge),
            )
          : null,
    );
    final cancel = WinButton(
      onTap: (_) => Navigator.pop(context),
      child: '取消',
      style: regular ? .new(height: d.y(14), minWidth: 0, width: d.x(45), padding: .zero) : null,
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(.keyF, alt: true): _focus[0].requestFocus,
        const SingleActivator(.keyY, alt: true): _focus[1].requestFocus,
        const SingleActivator(.keyS, alt: true): _focus[2].requestFocus,
        const SingleActivator(.keyK, alt: true): () => setState(() => _strike = !_strike),
        const SingleActivator(.keyU, alt: true): () => setState(() => _underline = !_underline),
      },
      child: WinDialog(
        title: widget.title,
        padding: .zero,
        child: Div(
          style: .new(
            bgColor: paper,
            fontFamily: skin.controlFamily,
            fontSize: skin.controlFontSize,
            color: skin.controlInk,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final compact = regular && box.maxWidth + .1 >= d.x(287);
              final fields = [for (var i = 0; i < 3; i++) _field(i, compact ? d : null)];
              final effects = _effects(skin, paper, compact ? d : null);
              final sample = _preview(skin, paper, format, compact ? d : null);
              final script = WinComboBox<String>(
                value: _script,
                options: [for (final name in _examples.keys) .new(value: name)],
                onChanged: (v) {
                  if (v != null) setState(() => _script = v);
                },
                style: compact ? .new(bgColor: skin.paper, minHeight: 0, height: d.editHeight) : null,
              );
              if (!compact) {
                final wide = box.maxWidth >= 440 * scale;
                final specimen = Column(
                  mainAxisSize: .min,
                  crossAxisAlignment: .stretch,
                  spacing: 8,
                  children: [sample, const Text('字符集(R):'), script],
                );
                return Padding(
                  padding: const .all(14),
                  child: Column(
                    mainAxisSize: .min,
                    crossAxisAlignment: .stretch,
                    spacing: 10,
                    children: [
                      if (wide) ...[
                        Row(
                          crossAxisAlignment: .start,
                          spacing: 10,
                          children: [
                            Expanded(flex: 5, child: fields[0]),
                            Expanded(flex: 4, child: fields[1]),
                            Expanded(flex: 3, child: fields[2]),
                          ],
                        ),
                        Row(
                          crossAxisAlignment: .start,
                          spacing: 10,
                          children: [
                            Expanded(child: effects),
                            Expanded(child: specimen),
                          ],
                        ),
                      ] else ...[
                        ...fields,
                        effects,
                        specimen,
                      ],
                      Wrap(alignment: .end, spacing: 8, runSpacing: 6, children: [ok, cancel]),
                    ],
                  ),
                );
              }
              Widget slot(int x, int y, int width, Widget child) =>
                  Positioned(left: d.x(x), top: d.y(y), width: d.x(width), child: child);
              return SizedBox(
                height: d.y(196),
                child: Stack(
                  children: [
                    slot(7, 7, 98, fields[0]),
                    slot(110, 7, 74, fields[1]),
                    slot(190, 7, 36, fields[2]),
                    slot(7, 97, 98, effects),
                    slot(110, 97, 116, sample),
                    slot(110, 147, 116, const Text('字符集(R):')),
                    slot(110, 157, 116, script),
                    slot(231, 16, 45, ok),
                    slot(231, 32, 45, cancel),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _field(int index, _DialogUnits? d) {
    final (label, options, value, valid) = switch (index) {
      0 => ('字体(F):', _fontNames, _family, _name != null),
      1 => ('字形(Y):', _faces, _face, _styles.contains(_face)),
      _ => ('大小(S):', _sizes, _size, _pt != null),
    };
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        SizedBox(height: d == null ? null : d.y(16) - d.y(7), child: Text(label)),
        WinSimpleComboBox(
          key: ValueKey(label),
          value: value,
          focusNode: _focus[index],
          autofocus: index == 0,
          options: options,
          semanticLabel: label,
          error: !valid,
          height: d == null ? null : d.y(index == 2 && d.dpi == 1 ? 85 : 91) - d.y(16),
          rowHeight: d != null && index == 2 && d.dpi == 1 ? 17 : null,
          onChanged: (v) => setState(() {
            switch (index) {
              case 0:
                _family = v;
              case 1:
                _face = v;
              default:
                _size = v;
            }
          }),
          onSubmitted: (_) => _accept(),
        ),
      ],
    );
  }

  Widget _effects(ControlSkin skin, Color paper, _DialogUnits? d) {
    final color = _ink?.toARGB32();
    final swatch = d?.x(17) ?? 24.0;
    final left = d == null ? 10.0 : d.x(13) - d.x(7);
    final entries = <int, String>{
      -1: '自动',
      ..._colors,
      if (color != null && !_colors.containsKey(color)) color: WinColorPalette.hex(_ink!),
    };
    return SizedBox(
      height: d?.y(72),
      child: WinGroupBox(
        title: '效果',
        background: paper,
        padding: .fromLTRB(left, d == null ? 6 : d.y(110) - d.y(97) - 16, d?.x(10) ?? 10, 4),
        child: Column(
          crossAxisAlignment: .start,
          mainAxisSize: .min,
          spacing: d == null ? 7 : d.y(13) - d.y(10),
          children: [
            WinCheckbox(
              label: '删除线(K)',
              style: d == null ? null : .new(minHeight: d.y(10)),
              value: _strike,
              onChanged: (v) => setState(() => _strike = v),
            ),
            WinCheckbox(
              label: '下划线(U)',
              style: d == null ? null : .new(minHeight: d.y(10)),
              value: _underline,
              onChanged: (v) => setState(() => _underline = v),
            ),
            const Text('颜色(C):'),
            WinComboBox<int>(
              value: color ?? -1,
              selectedLeadingWidth: swatch,
              semanticLabel: '字体颜色',
              options: [
                for (final entry in entries.entries)
                  .new(
                    value: entry.key,
                    label: entry.value,
                    leading: Div(
                      style: .new(
                        width: swatch,
                        height: d == null ? 14 : d.editHeight - 8 / d.dpi,
                        bgColor: entry.key == -1 ? skin.ink : .new(entry.key),
                      ),
                    ),
                  ),
              ],
              style: d == null ? null : .new(bgColor: skin.paper, minHeight: 0, height: d.editHeight),
              onChanged: (v) => setState(() => _ink = v == null || v == -1 ? null : .new(v)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _preview(ControlSkin skin, Color paper, WinTextFormat? format, _DialogUnits? d) => WinGroupBox(
    title: '示例',
    background: paper,
    padding: const .fromLTRB(8, 4, 8, 4),
    child: SizedBox(
      height: d == null ? 78 : d.y(43) - 24,
      child: Center(
        child: format == null
            ? Text(_pt == null ? '字号范围：1–144 磅' : '请从列表中选择')
            : FittedBox(
                fit: .scaleDown,
                child: Text(_examples[_script]!, style: format.style.copyWith(color: format.color ?? skin.controlInk)),
              ),
      ),
    ),
  );
}
