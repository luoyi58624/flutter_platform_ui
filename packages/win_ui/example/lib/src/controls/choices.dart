import 'package:core_widgets/cores.dart' show SelectionArea;
import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 同一批候选供组合框和自由输入建议演示；历史模式不替用户提交。
class const ChoiceSample({super.key}) extends StatefulWidget {
  @override
  State<ChoiceSample> createState() => _Choices();
}

class _Choices extends State<ChoiceSample> {
  static const _places = <SelectOption<String>>[
    .new(value: '北京', leading: WinIcon(.home)),
    .new(value: '上海'),
    .new(value: '广州'),
    .new(value: '深圳'),
    .new(value: '杭州'),
    .new(value: '成都'),
    .new(value: '西安'),
    .new(value: '重庆'),
    .new(value: '南京'),
    .new(value: '武汉'),
    .new(value: '苏州'),
    .new(value: '厦门'),
    .new(value: '暂不可用', disabled: true),
  ];
  String? _from = '北京', _to = '杭州';
  List<String> _stops = const ['南京'];
  String _note = '可输入城市名，使用上下键选择。';
  bool _locked = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoGroup('组合框', [
        DemoField(
          '出发城市',
          Select<String>(
            key: const ValueKey('origin'),
            options: _places,
            value: _from,
            disabled: _locked,
            onChanged: (v) => setState(() => _from = v),
          ),
        ),
        DemoField(
          '到达城市',
          Select<String>(
            key: const ValueKey('destination'),
            options: _places,
            value: _to,
            searchable: true,
            clearable: true,
            disabled: _locked,
            placeholder: '搜索城市',
            onChanged: (v) => setState(() => _to = v),
          ),
        ),
        DemoField(
          '途经城市',
          Select<String>.multi(
            key: const ValueKey('stops'),
            options: _places,
            values: _stops,
            max: 3,
            disabled: _locked,
            placeholder: '最多选择三个城市',
            onValuesChanged: (values) => setState(() => _stops = values),
          ),
        ),
        Checkbox.toggle(label: '禁用组合框', value: _locked, onChanged: (v) => setState(() => _locked = v)),
        Text([_from ?? '起点', ..._stops, _to ?? '终点'].join('  →  ')),
      ]),
      DemoGroup('搜索建议', [
        WinSearchBox<String>(
          placeholder: '查找城市',
          suggestions: (query) => _places.where((e) => e.value.contains(query.trim())).toList(),
          onSelected: (v) => setState(() => _note = '选择了建议：$v'),
          onSubmitted: (v) => setState(() => _note = v.trim().isEmpty ? '请输入城市名' : '提交了查询：$v'),
        ),
        Text(_note),
      ]),
    ],
  );
}

/// 一万条候选只在访问时生成。按值跳转和首字搜索无需分配其余文件名或选项。
class const ListSample({super.key}) extends StatefulWidget {
  @override
  State<ListSample> createState() => _Lists();
}

class _Lists extends State<ListSample> {
  static final _files = WinListSource<int>(
    itemCount: 10000,
    itemAt: (i) => .new(value: i, label: _name(i), leading: const WinStockIcon(.text), disabled: i == 5),
    indexOfValue: (value) => value,
    findPrefix: (prefix, start) => '报告 '.startsWith(prefix) ? (start == 5 ? 6 : start) : null,
  );
  static String _name(int i) => '报告 ${(i + 1).toString().padLeft(5, '0')}.txt';
  static const _fields = <SelectOption<String>>[
    .new(value: '名称', disabled: true),
    .new(value: '修改日期'),
    .new(value: '类型'),
    .new(value: '大小'),
    .new(value: '作者'),
    .new(value: '标题'),
    .new(value: '标记'),
  ];
  Set<int> _selected = {0};
  Set<String> _checked = {'名称', '大小', '修改日期'};
  String _status = 'Ctrl 可切换单项，Shift 可连续选择。双击或按 Enter 查看文件名。';

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoPair(
        DemoGroup('扩展选择', [
          SizedBox(
            height: 222,
            child: WinListBox<int>(
              key: const ValueKey('reports'),
              semanticLabel: '报告列表',
              options: _files,
              selected: _selected,
              mode: .extended,
              onChanged: (v) => setState(() => _selected = v),
              onActivate: (i) => setState(() => _status = '打开：${_name(i)}'),
            ),
          ),
          DemoCommands([
            Text('已选择 ${_selected.length} / ${_files.length} 个项目'),
            WinHyperlink(
              _selected.contains(_files.length - 1) ? '首项' : '末项',
              key: const ValueKey('jump-report'),
              onPressed: () => setState(() {
                final last = _files.length - 1;
                _selected = {_selected.contains(last) ? 0 : last};
              }),
            ),
          ]),
        ]),
        DemoGroup('复选列表', [
          SizedBox(
            height: 222,
            child: WinListBox<String>(
              key: const ValueKey('columns'),
              semanticLabel: '显示的列',
              options: _fields,
              selected: _checked,
              mode: .checked,
              onChanged: (v) => setState(() => _checked = v),
            ),
          ),
          Text('显示 ${_checked.length} 列'),
        ]),
      ),
      Text(_checked.join('   |   ')),
      WinInfoBar(_status),
    ],
  );
}

/// 文本和多行框共用一份本地草稿。只读与禁用能单独试用，不写入实际磁盘。
class const InputSample({super.key}) extends StatefulWidget {
  @override
  State<InputSample> createState() => _Inputs();
}

class _Inputs extends State<InputSample> {
  final _title = ValueNotifier('每周例会');
  final _body = ValueNotifier('确认本周进度。\n整理下周的工作计划。');
  bool _readOnly = false, _disabled = false;
  String _result = '';

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      DemoGroup('文本框', [
        DemoField(
          '主题',
          Input(
            key: const ValueKey('subject'),
            modelValue: _title,
            themeData: WinInputThemeData(clearable: true, prefix: const WinIcon(.mail)),
            maxLength: 40,
            readOnly: _readOnly,
            disabled: _disabled,
            placeholder: '请输入主题',
          ),
        ),
        DemoField(
          '正文',
          Input.textarea(
            modelValue: _body,
            minLine: 4,
            maxLine: 4,
            readOnly: _readOnly,
            disabled: _disabled,
            placeholder: '在此输入文字',
          ),
        ),
        DemoCommands([
          Checkbox.toggle(label: '只读', value: _readOnly, onChanged: (v) => setState(() => _readOnly = v)),
          Checkbox.toggle(label: '禁用', value: _disabled, onChanged: (v) => setState(() => _disabled = v)),
        ]),
      ]),
      DemoGroup('可选择的文字', [
        Button(
          key: const ValueKey('preview-text'),
          disabled: _disabled,
          onTap: (_) => setState(() => _result = '${_title.value}\n${_body.value}'),
          child: '预览',
        ),
        SelectionArea(child: Text(_result.isEmpty ? '按“预览”查看结果。试试拖选、右键复制和 Ctrl+A。' : _result)),
      ]),
    ],
  );
}
