import 'package:core_widgets/base_widgets.dart' show Radio, Input;
import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/flutter_widgets.dart';

import '../../components/form/combo_box/index.dart';
import '../../components/form/input/index.dart';
import '../../components/data/page_preview/index.dart';
import '../../components/skin/index.dart';
import '../dialog/index.dart';
import '../dialog_units/index.dart';

/// 经典页面设置。仅收集纸张、方向与页边距，不查询驱动或更改宿主打印设置。
abstract final class WinPageSetupDialog {
  /// 接受后返回新设置，取消返回 null。[sources] 是可用纸盒，为空时禁用来源选项。
  static Future<WinPageSettings?> show(
    BuildContext context, {
    WinPageSettings initial = const .new(),
    List<String> sources = const [],
    String title = '页面设置',
  }) {
    if (!initial.valid) throw ArgumentError.value(initial, 'initial', '初始设置必须保留可打印面积');
    final trays = <String>{
      for (final name in sources)
        if (name.trim().isNotEmpty) name,
    };
    return WinDialog.show<WinPageSettings>(
      context,
      widthBuilder: (context) => ControlSkin.of(context).classic ? DialogUnits.of(context).x(240) + 2 : 400,
      builder: (_) => _PageSetup(title, initial, trays.toList(growable: false)),
    );
  }
}

class const _PageSetup(final String title, final WinPageSettings initial, final List<String> trays)
    extends StatefulWidget {
  @override
  State<_PageSetup> createState() => _PageSetupState();
}

class _PageSetupState extends State<_PageSetup> {
  static const _labels = ['左(L):', '右(R):', '上(T):', '下(B):'];
  static final _number = RegExp(r'^(?:[0-9]+(?:\.[0-9]{0,2})?|\.[0-9]{1,2})$');
  final _focus = List.generate(6, (_) => FocusNode());
  late WinPaperSize _paper = widget.initial.paper;
  late bool _wide = widget.initial.landscape;
  late String? _tray = widget.trays.contains(widget.initial.source)
      ? widget.initial.source
      : widget.trays.isEmpty
      ? widget.initial.source
      : widget.trays.first;
  late final _m = widget.initial.margins;
  late final _text = [
    for (final n in [_m.left, _m.right, _m.top, _m.bottom]) n.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), ''),
  ];
  late WinPageSettings _preview = widget.initial;
  String? _error;
  final _bad = <int>{};

  @override
  void dispose() {
    for (final node in _focus) {
      node.dispose();
    }
    super.dispose();
  }

  /// 允许暂时输入空串或小数点。非法草稿只标记相关的边，不覆盖最后一次可用的预览。
  void _change(VoidCallback fn) => setState(() {
    fn();
    _bad.clear();
    final values = <double>[];
    for (var i = 0; i < 4; i++) {
      final raw = _text[i].trim();
      final v = _number.hasMatch(raw) ? double.tryParse(raw) : null;
      if (v == null || !v.isFinite) _bad.add(i);
      values.add(v ?? 0);
    }
    if (_bad.isNotEmpty) {
      _error = '请输入非负毫米数（最多两位小数）';
      return;
    }
    final margins = EdgeInsets.fromLTRB(values[0], values[2], values[1], values[3]);
    final next = WinPageSettings(paper: _paper, landscape: _wide, source: _tray, margins: margins);
    if (!next.valid) {
      if (margins.horizontal >= next.millimeters.width) _bad.addAll([0, 1]);
      if (margins.vertical >= next.millimeters.height) _bad.addAll([2, 3]);
      _error = '页边距超出纸张大小';
      return;
    }
    _preview = next;
    _error = null;
  });

  void _accept() {
    if (_error == null && ModalRoute.isCurrentOf(context) == true) {
      Navigator.pop(
        context,
        WinPageSettings(paper: _paper, landscape: _wide, source: _tray, margins: _preview.margins),
      );
    }
  }

  Widget _paperBox(DialogUnits? d) => WinComboBox<WinPaperSize>(
    value: _paper,
    focusNode: _focus[0],
    semanticLabel: '纸张大小',
    options: [for (final p in WinPaperSize.values) .new(value: p, label: p.nameOnPaper)],
    style: d == null ? null : .new(height: d.editHeight + 1 / d.dpi, minHeight: 0),
    onChanged: (v) {
      if (v != null) _change(() => _paper = v);
    },
  );
  Widget _sourceBox(DialogUnits? d) => WinComboBox<String>(
    focusNode: _focus[1],
    semanticLabel: '纸张来源',
    disabled: widget.trays.isEmpty,
    value: _tray,
    options: [for (final name in widget.trays) .new(value: name)],
    style: d == null ? null : .new(height: d.editHeight + 1 / d.dpi, minHeight: 0),
    onChanged: (v) {
      if (v != null) _change(() => _tray = v);
    },
  );
  Widget _radio(bool horizontal) => Radio.toggle(
    toggleable: false,
    style: const .new(alignment: AlignmentDirectional.centerStart),
    label: horizontal ? '横向(A)' : '纵向(O)',
    value: _wide == horizontal,
    onChanged: (v) {
      if (v) _change(() => _wide = horizontal);
    },
  );
  Widget _margin(int i, DialogUnits? d) => Input(
    key: ValueKey(_labels[i]),
    focusNode: _focus[i + 2],
    value: _text[i],
    maxLength: 6,
    themeData: WinInputThemeData(error: _bad.contains(i)),
    style: d?.editStyle,
    onChanged: (v) => _change(() => _text[i] = v),
    onSubmitted: (_) => _accept(),
  );

  /// 原生模板为 240×240 个对话框单位。标签、框线与编辑器独立对齐。
  List<Widget> _classic(DialogUnits d, Color paper) {
    final slot = d.slot;
    return [
      slot(0, 0, 240, WinPagePreview(settings: _preview, height: d.y(96)), h: 96),
      slot(8, 96, 224, PaperDialog.frame('纸张', paper), h: 56),
      slot(16, 112, 36, const Text('大小(Z):')),
      slot(64, 110, 160, _paperBox(d)),
      slot(
        16,
        132,
        36,
        Div(
          style: .new(color: widget.trays.isEmpty ? ControlSkin.of(context).disabledInk : null),
          child: '来源(S):',
        ),
      ),
      slot(64, 130, 160, _sourceBox(d)),
      slot(8, 156, 64, PaperDialog.frame('方向', paper), h: 56),
      slot(16, 170, 50, _radio(false), h: 12),
      slot(16, 190, 50, _radio(true), h: 12),
      slot(80, 156, 152, PaperDialog.frame('页边距(毫米)', paper), h: 56),
      for (var i = 0; i < 4; i++) ...[
        slot(88 + (i % 2) * 76, 172 + (i ~/ 2) * 20, 25, Text(_labels[i])),
        slot(118 + (i % 2) * 76, 170 + (i ~/ 2) * 20, 32, _margin(i, d)),
      ],
    ];
  }

  List<Widget> _flow(Color paper) => [
    WinPagePreview(settings: _preview, height: 136),
    PaperDialog.group('纸张', paper, [
      const Text('大小(Z):'),
      _paperBox(null),
      if (widget.trays.isNotEmpty) ...[const Text('来源(S):'), _sourceBox(null)],
    ]),
    PaperDialog.group('方向', paper, [
      Wrap(spacing: 12, children: [_radio(false), _radio(true)]),
    ]),
    PaperDialog.group('页边距（毫米）', paper, [
      for (var row = 0; row < 2; row++)
        Row(
          spacing: 10,
          children: [
            for (var i = 2 * row; i < 2 * row + 2; i++)
              Expanded(
                child: Column(crossAxisAlignment: .stretch, spacing: 4, children: [Text(_labels[i]), _margin(i, null)]),
              ),
          ],
        ),
    ]),
  ];

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(.keyZ, alt: true): _focus[0].requestFocus,
      if (widget.trays.isNotEmpty) const SingleActivator(.keyS, alt: true): _focus[1].requestFocus,
      const SingleActivator(.keyO, alt: true): () => _change(() => _wide = false),
      const SingleActivator(.keyA, alt: true): () => _change(() => _wide = true),
      const SingleActivator(.keyL, alt: true): _focus[2].requestFocus,
      const SingleActivator(.keyR, alt: true): _focus[3].requestFocus,
      const SingleActivator(.keyT, alt: true): _focus[4].requestFocus,
      const SingleActivator(.keyB, alt: true): _focus[5].requestFocus,
      const SingleActivator(.enter): _accept,
    },
    child: PaperDialog(
      title: widget.title,
      columns: 240,
      rows: 240,
      okLeft: 132,
      cancelLeft: 184,
      buttonTop: 220,
      onAccept: _error == null ? _accept : null,
      desktop: _classic,
      flow: _flow,
      error: _error,
    ),
  );
}
