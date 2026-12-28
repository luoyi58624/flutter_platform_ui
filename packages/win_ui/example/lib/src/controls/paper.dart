import 'package:win_example/src/desktop/device.dart' show Peripheral;
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 页面预览按纸张比例和实际毫米数更新，不把方向变化折成一个旋转变换。
class const PaperSample({super.key}) extends StatefulWidget {
  @override
  State<PaperSample> createState() => _Paper();
}

class _Paper extends State<PaperSample> {
  WinPageSettings _paper = const .new();

  Future<void> _show() async {
    final settings = await WinPageSetupDialog.show(context, initial: _paper, sources: const ['自动选择', '纸盒 1', '手动进纸']);
    if (mounted && settings != null) setState(() => _paper = settings);
  }

  String _mm(double n) => n == n.round() ? '${n.round()}' : '$n';

  @override
  Widget build(BuildContext context) {
    final size = _paper.millimeters, margins = _paper.margins;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 12,
      children: [
        DemoPair(
          Div(
            style: .new(bgColor: .new(ThemeModeProvider.isDark(context) ? 0xff232323 : 0xffdcdcdc)),
            child: SizedBox(
              width: double.infinity,
              child: WinPagePreview(settings: _paper, height: 210),
            ),
          ),
          DemoGroup('纸张', [
            WinPropertyRow('大小', _paper.paper.nameOnPaper, labelWidth: 68),
            WinPropertyRow('方向', _paper.landscape ? '横向' : '纵向', labelWidth: 68),
            WinPropertyRow('来源', _paper.source ?? '自动选择', labelWidth: 68),
            WinPropertyRow('尺寸', '${_mm(size.width)} × ${_mm(size.height)} mm', labelWidth: 68),
          ]),
        ),
        Text(
          '页边距（毫米）    左 ${_mm(margins.left)}    右 ${_mm(margins.right)}    上 ${_mm(margins.top)}    下 ${_mm(margins.bottom)}',
        ),
        DemoCommands([
          WinButton(key: const ValueKey('page-open'), onTap: (_) => _show(), child: '页面设置…'),
          WinButton(
            key: const ValueKey('page-default'),
            onTap: (_) => setState(() => _paper = const .new()),
            child: '还原默认值',
          ),
        ]),
      ],
    );
  }
}

/// 使用桌面会话中配对的打印机。只展示请求和输出次序，不访问设备或创建系统打印任务。
class const PrintSample({super.key}) extends StatefulWidget {
  @override
  State<PrintSample> createState() => _Print();
}

class _Print extends State<PrintSample> {
  WinPrintRequest? _last;
  bool _selection = true;

  Future<void> _show() async {
    final device = DesktopSession.of(context).device;
    final network = Peripheral.printer.nameOnDevice;
    final job = await WinPrintDialog.show(
      context,
      pageCount: 8,
      selection: _selection ? (first: 3, last: 5) : null,
      selected: _last?.printer.name ?? device.printer,
      printers: [
        for (final name in device.printers)
          .new(
            name,
            location: name == network ? 'WLAN' : 'PORTPROMPT:',
            available: name != network || device.connected(.printer),
          ),
      ],
      settings: _last?.settings ?? const .new(),
    );
    if (mounted && job != null) setState(() => _last = job);
  }

  @override
  Widget build(BuildContext context) {
    final job = _last, name = DesktopSession.of(context).device.printer;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 10,
      children: [
        WinCommandLink(key: const ValueKey('print-open'), title: '打印…', note: '选择打印机、页码范围和份数', onPressed: _show),
        WinCheckbox(
          key: const ValueKey('print-selection'),
          label: '文档中已选中第 3 至 5 页',
          value: _selection,
          onChanged: (v) => setState(() => _selection = v),
        ),
        DemoGroup('打印预览', [
          WinPropertyRow('打印机', job?.printer.name ?? name, leading: const WinIcon(.print)),
          WinPropertyRow(
            '页数',
            job == null ? '8 页，1 份' : '${job.last - job.first + 1} 页，${job.copies} 份，共 ${job.count} 页',
          ),
          WinPropertyRow(
            '顺序',
            job == null ? '1, 2, 3, 4, 5, 6, 7, 8' : '${job.pages.take(12).join(', ')}${job.count > 12 ? ' …' : ''}',
          ),
        ]),
        const Text('仅预览本次选择，不会打印或保存文件。'),
      ],
    );
  }
}
