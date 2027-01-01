import 'package:core_widgets/base_widgets.dart' show Checkbox, Radio, Button, Input, InputNumber;
import 'package:core_widgets/style.dart' show Style;
import 'package:core_widgets/cores.dart' show Text, TextPainter;
import 'package:core_widgets/flutter_widgets.dart';

import '../../components/form/combo_box/index.dart';
import '../../components/form/input/index.dart';
import '../../components/data/page_preview/index.dart';
import '../../components/skin/index.dart';
import '../dialog/index.dart';
import '../dialog_units/index.dart';
import '../page_setup/index.dart';

/// 由应用提供的一台打印机。名称是同一选择器内的唯一标识；离线项可查看，但不能提交。
@immutable
class const WinPrinter(
  final String name, {
  final String? model,
  final String location = '',
  final String comment = '',
  final bool available = true,
});

/// 用户明确确认的打印请求。仅包含参数，不持有文档、平台句柄或执行打印的能力。
@immutable
class const WinPrintRequest({
  required final WinPrinter printer,
  required final int first,
  required final int last,
  required final int copies,
  required final bool collate,
  required final WinPageSettings settings,
}) {
  this : assert(first > 0 && first <= last), assert(copies > 0);

  /// 含副本的页数。页码从 1 开始且包括首尾两页。
  int get count => (last - first + 1) * copies;

  /// 按逐份或逐页的实际输出顺序惰性提供页码，不为大文档建立页码数组。
  Iterable<int> get pages sync* {
    final span = last - first + 1;
    final total = count;
    for (var i = 0; i < total; i++) {
      yield first + (collate ? i % span : i ~/ copies);
    }
  }
}

/// Windows 打印参数对话框。“属性”进入页面设置，两个窗口都不会访问系统打印队列。
abstract final class WinPrintDialog {
  /// [printers] 由应用传入，[selected] 是首选打印机名。
  /// [selection] 是文档中已选的连续页范围，两端均包含；未提供时禁用选定范围。
  /// 关闭或取消会丢弃这些窗口中的完整草稿，返回 null。
  static Future<WinPrintRequest?> show(
    BuildContext context, {
    required int pageCount,
    required List<WinPrinter> printers,
    String? selected,
    ({int first, int last})? selection,
    WinPageSettings settings = const .new(),
    String title = '打印',
  }) {
    if (pageCount < 1 || pageCount > 0x7fffffff) throw RangeError.range(pageCount, 1, 0x7fffffff, 'pageCount');
    if (printers.isEmpty ||
        printers.any((p) => p.name.trim().isEmpty) ||
        printers.map((p) => p.name).toSet().length != printers.length) {
      throw ArgumentError.value(printers, 'printers', '必须提供名称非空、各不相同的打印机');
    }
    if (selection != null && (selection.first < 1 || selection.last > pageCount || selection.first > selection.last)) {
      throw ArgumentError.value(selection, 'selection', '选定范围必须位于文档内');
    }
    if (!settings.valid) throw ArgumentError.value(settings, 'settings', '页面必须有可打印区域');
    final list = List<WinPrinter>.unmodifiable(printers);
    final initial = list.where((p) => p.name == selected).firstOrNull ?? list.first;
    return WinDialog.show<WinPrintRequest>(
      context,
      widthBuilder: (context) => ControlSkin.of(context).classic ? DialogUnits.of(context).x(345) + 2 : 440,
      builder: (_) => _PrintSheet(title, pageCount, list, initial, selection, settings),
    );
  }
}

class const _PrintSheet(
  final String title,
  final int count,
  final List<WinPrinter> printers,
  final WinPrinter printer,
  final ({int first, int last})? selection,
  final WinPageSettings settings,
) extends StatefulWidget {
  @override
  State<_PrintSheet> createState() => _PrintState();
}

enum _Pages { all, span, selected }

class _PrintState extends State<_PrintSheet> {
  late WinPrinter _printer = widget.printer;
  late WinPageSettings _settings = widget.settings;
  late final _bounds = ['1', widget.count.toString()];
  final _focus = List.generate(4, (_) => FocusNode());
  _Pages _mode = .all;
  num? _copies = 1;
  bool _group = false;
  static const _labels = ['全部(A)', '页码范围(G)', '选定范围(S)'];
  static const _details = ['状态:', '类型:', '位置:', '备注:'];

  @override
  void dispose() {
    for (final node in _focus) {
      node.dispose();
    }
    super.dispose();
  }

  int _page(int i) => int.tryParse(_bounds[i].trim(), radix: 10) ?? 0;
  ({int first, int last}) get _range => switch (_mode) {
    .all => (first: 1, last: widget.count),
    .span => (first: _page(0), last: _page(1)),
    .selected => widget.selection!,
  };
  bool get _collatable => (_copies ?? 0) > 1 && _range.last > _range.first;

  String? get _problem {
    if (!_printer.available) return '当前打印机不可用';
    final range = _range;
    if (range.first < 1 || range.last > widget.count || range.first > range.last) {
      return '请输入 1 至 ${widget.count} 之间的有效页码范围';
    }
    if (_copies == null || _copies! < 1 || _copies! > 999 || _copies! % 1 != 0) return '份数应为 1 至 999 的整数';
    return null;
  }

  void _accept() {
    if (_problem != null || ModalRoute.isCurrentOf(context) != true) return;
    final pages = _range;
    Navigator.pop(
      context,
      WinPrintRequest(
        printer: _printer,
        first: pages.first,
        last: pages.last,
        copies: _copies!.toInt(),
        collate: _group && _collatable,
        settings: _settings,
      ),
    );
  }

  Future<void> _properties() async {
    final next = await WinPageSetupDialog.show(context, initial: _settings);
    if (mounted && next != null) setState(() => _settings = next);
  }

  void _select(_Pages mode) {
    if (mode == .selected && widget.selection == null) return;
    setState(() => _mode = mode);
    if (mode == .span) _focus[1].requestFocus();
  }

  Widget _radio(_Pages mode) => Radio.toggle(
    toggleable: false,
    value: _mode == mode,
    label: _labels[mode.index],
    disabled: mode == .selected && widget.selection == null,
    style: const .new(alignment: AlignmentDirectional.centerStart),
    onChanged: (v) {
      if (v) _select(mode);
    },
  );

  Widget _printers(DialogUnits? d) => WinComboBox<String>(
    value: _printer.name,
    focusNode: _focus[0],
    semanticLabel: '打印机名称',
    options: [for (final p in widget.printers) .new(value: p.name)],
    style: d == null ? null : .new(height: d.editHeight + 1 / d.dpi, minHeight: 0),
    onChanged: (name) {
      if (name != null) setState(() => _printer = widget.printers.firstWhere((p) => p.name == name));
    },
  );

  Widget _propertiesButton(DialogUnits? d) => Button(
    child: '属性(P)...',
    onTap: (_) => _properties(),
    style: d?.buttonStyle(ControlSkin.of(context), columns: 60),
  );

  Widget _field(int i, DialogUnits? d) {
    final page = _page(i);
    return Input(
      key: ValueKey(i == 0 ? '从(F):' : '到(T):'),
      focusNode: _focus[1 + i],
      value: _bounds[i],
      maxLength: 10,
      themeData: WinInputThemeData(error: _mode == .span && (page < 1 || page > widget.count || _page(0) > _page(1))),
      style: d?.editStyle,
      onFocus: (_) {
        if (_mode != .span) setState(() => _mode = .span);
      },
      onChanged: (v) => setState(() {
        _mode = .span;
        _bounds[i] = v;
      }),
      onSubmitted: (_) => _accept(),
    );
  }

  Widget _quantity(DialogUnits? d) => InputNumber(
    value: _copies,
    min: 1,
    max: 999,
    precision: 0,
    focusNode: _focus[3],
    themeData: WinInputThemeData(increaseLabel: '增加份数', decreaseLabel: '减少份数'),
    style: d == null ? null : .new(height: d.y(12), minHeight: 0),
    onChanged: (value) => setState(() => _copies = value),
  );

  Widget get _collate => Checkbox.toggle(
    label: '自动分页(O)',
    value: _group && _collatable,
    disabled: !_collatable,
    style: const .new(alignment: AlignmentDirectional.centerStart),
    onChanged: (v) => setState(() => _group = v),
  );

  List<String> get _info => [
    _printer.available ? '准备就绪' : '脱机',
    _printer.model ?? _printer.name,
    _printer.location,
    _printer.comment,
  ];

  /// PrintDlgW 的标准对话框为 345 × 188 个单位。份数框保留原生双向步进键。
  List<Widget> _classic(DialogUnits d, Color paper) {
    final slot = d.slot, values = _info;
    return [
      slot(8, 4, 330, PaperDialog.frame('打印机', paper), h: 84),
      slot(16, 20, 36, const Text('名称(N):')),
      slot(52, 18, 186, _printers(d)),
      slot(266, 17, 60, _propertiesButton(d)),
      for (var i = 0; i < 4; i++) ...[
        slot(16, 36 + 12 * i, 30, Text(_details[i])),
        slot(52, 36 + 12 * i, 262, Text(values[i], style: const .new(maxLines: 1, textOverflow: .ellipsis))),
      ],
      slot(9, 92, 179, PaperDialog.frame('打印范围', paper), h: 64),
      for (final mode in _Pages.values)
        slot(14, 106 + 16 * mode.index, mode == .selected ? 64 : 57, _radio(mode), h: 12),
      slot(73, 124, 24, const Text('从(F):', style: .new(textAlign: .right))),
      slot(100, 122, 26, _field(0, d)),
      slot(130, 124, 24, const Text('到(T):', style: .new(textAlign: .right))),
      slot(157, 122, 26, _field(1, d)),
      slot(193, 92, 145, PaperDialog.frame('份数', paper), h: 64),
      slot(201, 108, 75, const Text('份数(C):')),
      slot(d.dpi < 1.5 ? 289 : 296, 106, d.dpi < 1.5 ? 27 : 21, _quantity(d)),
      slot(202, 123, 76, CustomPaint(painter: _Sheets(_group && _collatable, d.dpi)), h: 24),
      slot(278, 130, 56, _collate, h: 11),
    ];
  }

  List<Widget> _flow(Color paper) {
    final values = _info;
    return [
      PaperDialog.group('打印机', paper, [
        _printers(null),
        for (var i = 0; i < 4; i++)
          if (values[i].isNotEmpty) Text('${_details[i]}  ${values[i]}'),
        _propertiesButton(null),
      ]),
      PaperDialog.group('打印范围', paper, [
        _radio(.all),
        _radio(.span),
        Row(
          spacing: 8,
          children: [
            for (var i = 0; i < 2; i++)
              Expanded(
                child: Column(
                  crossAxisAlignment: .stretch,
                  spacing: 4,
                  children: [Text(i == 0 ? '从(F):' : '到(T):'), _field(i, null)],
                ),
              ),
          ],
        ),
        _radio(.selected),
      ]),
      PaperDialog.group('份数', paper, [const Text('份数(C):'), _quantity(null), _collate]),
    ];
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(.keyN, alt: true): _focus[0].requestFocus,
      const SingleActivator(.keyP, alt: true): _properties,
      const SingleActivator(.keyA, alt: true): () => _select(.all),
      const SingleActivator(.keyG, alt: true): () => _select(.span),
      const SingleActivator(.keyS, alt: true): () => _select(.selected),
      const SingleActivator(.keyF, alt: true): _focus[1].requestFocus,
      const SingleActivator(.keyT, alt: true): _focus[2].requestFocus,
      const SingleActivator(.keyC, alt: true): _focus[3].requestFocus,
      if (_collatable) const SingleActivator(.keyO, alt: true): () => setState(() => _group = !_group),
      const SingleActivator(.enter): _accept,
    },
    child: PaperDialog(
      title: widget.title,
      columns: 345,
      rows: 188,
      okLeft: 236,
      cancelLeft: 290,
      buttonTop: 164,
      error: _problem,
      onAccept: _problem == null ? _accept : null,
      desktop: _classic,
      flow: _flow,
    ),
  );
}

/// 逐页时为三组 11、22、33，逐份时为两组 123。图示与页码生成共用同一状态。
class _Sheets extends CustomPainter {
  const _Sheets(this.collated, this.dpi);
  final bool collated;
  final double dpi;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    // 系统分页示意是固定物理尺寸的位图，DPI 变化时只调整居中位置。
    canvas.scale(1 / dpi);
    final fill = Paint()..color = const .new(0xffffffff);
    final edge = Paint()
      ..color = const .new(0xff999999)
      ..style = .stroke;
    final label = TextPainter(textDirection: .ltr);
    final page = Path()
      ..moveTo(0, 0)
      ..lineTo(12, 0)
      ..lineTo(17, 5)
      ..lineTo(17, 22)
      ..lineTo(0, 22)
      ..close()
      ..moveTo(12, 0)
      ..lineTo(12, 5)
      ..lineTo(17, 5);
    for (var i = 0; i < 6; i++) {
      final f = collated ? i % 3 : i % 2;
      final group = collated ? i ~/ 3 : i ~/ 2;
      final x = group * (collated ? 51 : 34) + 11 * (collated ? 2 - f : 1 - f) - 49;
      final y = f * 6 - (collated ? 17 : 14);
      final origin = Offset(x.toDouble(), y.toDouble());
      final path = page.shift(origin);
      canvas.drawPath(path, fill);
      canvas.drawPath(path, edge);
      label.text = TextSpan(
        text: '${collated ? 3 - f : group + 1}',
        style: Style.toTextStyle(const .new(color: .new(0xff000000), fontSize: 12)),
      );
      label.layout();
      label.paint(canvas, origin + const Offset(5, 6));
    }
    label.dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Sheets old) => old.collated != collated || old.dpi != dpi;
}
