import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 项目成员表：选择、排序和展开按成员编号保留，编辑草稿只在确认后提交。
class TableExample extends StatefulWidget {
  const TableExample({super.key});
  @override
  State<TableExample> createState() => _TableExampleState();
}

class _TableExampleState extends State<TableExample> {
  List<TableRow> _members = const [
    {'id': 1, 'name': '林知夏', 'role': '产品经理', 'pending': 3, 'task': '确认下个版本需求范围'},
    {'id': 2, 'name': '陈屿', 'role': '交互设计', 'pending': 5, 'task': '评审账户中心交互稿'},
    {'id': 3, 'name': '周言', 'role': '客户端开发', 'pending': 8, 'task': '接入消息列表分页'},
    {'id': 4, 'name': '许清禾', 'role': '服务端开发', 'pending': 6, 'task': '优化成员搜索接口'},
    {'id': 5, 'name': '方远', 'role': '客户端开发', 'pending': 4, 'task': '适配桌面端快捷键'},
    {'id': 6, 'name': '沈安', 'role': '测试工程师', 'pending': 2, 'task': '回归支付与退款流程'},
  ];
  bool _developersOnly = false;
  late final _data = TableController(rowKey: 'id', data: _members, emptyBuilder: (_, _) => '没有符合条件的成员')
    ..selectedRowKeys = [2, 3];
  ({bool compact, bool inlineEdit, double pendingWidth})? _layout;

  /// 合并当前可见数据，保留原先被筛掉的成员，但不复活已经删除的可见行。
  /// 控制器不替换，因此排序、展开与跨筛选的选择都能保留。
  void _refresh({bool? developersOnly, TableRow? edited}) {
    bool developer(TableRow row) => (row['role'] as String).endsWith('开发');
    final visible = {for (final row in _data.data) row['id']: row};
    if (edited != null) visible[edited['id']] = edited;
    _members = [
      for (final old in _members)
        if (visible.remove(old['id']) case final latest?) latest else if (_developersOnly && !developer(old)) old,
      ...visible.values,
    ];
    _developersOnly = developersOnly ?? _developersOnly;
    _data.update(data: _developersOnly ? _members.where(developer) : _members);
  }

  List<TableColumn> _columns(bool compact, bool inlineEdit, double pendingWidth) => [
    TableColumn(type: .checkbox, selectable: (row) => row['id'] != 1),
    TableColumn(
      type: .expanded,
      slotBuilder: (_, cell) => Column(
        crossAxisAlignment: .start,
        mainAxisSize: .min,
        children: [
          Div(child: '${cell.row['role']} · ${cell.row['task']}'),
          if (!inlineEdit)
            Button(
              key: ValueKey('edit-${cell.rowKey}'),
              variant: .text,
              type: .primary,
              onTap: (_) => _edit(cell.row),
              child: '编辑成员',
            ),
        ],
      ),
    ),
    TableColumn(prop: 'name', title: '成员', minWidth: compact ? 68 : 124, flex: 1.2),
    if (!compact) const TableColumn(prop: 'role', title: '项目角色', minWidth: 124),
    TableColumn(
      prop: 'pending',
      title: '待办',
      align: .end,
      width: pendingWidth,
      sort: true,
      initialSortAscending: false,
    ),
    if (inlineEdit)
      TableColumn(
        key: 'actions',
        title: '编辑',
        width: compact ? 52 : 88,
        align: .center,
        slotBuilder: (_, cell) => IconButton(
          icon: Icons.edit,
          tooltip: '编辑${cell.row['name']}',
          style: const Style(iconSize: 20),
          onTap: (event) {
            event.stopPropagation();
            _edit(cell.row);
          },
        ),
      ),
  ];

  Future<void> _edit(TableRow member) async {
    final id = member['id']!;
    final draft = <String, dynamic>{'name': member['name'], 'role': member['role'], 'pending': member['pending']};
    final saved = await Dialog.show<bool>(context, builder: (_) => _MemberEditor(draft));
    if (!mounted || saved != true) return;
    // 弹窗开启期间行序可能已变；只写本次修改的字段，不用旧快照覆盖其他更新。
    final latest = _data.rowByKey(id);
    if (latest == null) return;
    draft['name'] = (draft['name'] as String).trim();
    draft['pending'] = (draft['pending'] as num).toInt();
    _refresh(
      edited: {
        ...latest,
        for (final edit in draft.entries)
          if (edit.value != member[edit.key]) edit.key: edit.value,
      },
    );
  }

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '项目成员',
    child: LayoutBuilder(
      builder: (context, constraints) {
        // 窄屏把角色留在行详情内，切换宽度不重建控制器或清除操作状态。
        final compact = constraints.maxWidth < 560;
        final scaler = MediaQuery.textScalerOf(context);
        // 先保留两个独立热区、三字姓名与排序图标，不够一列时将编辑入口移入详情。
        final pendingWidth = compact ? (scaler.scale(12) * 2 + 34).clamp(64.0, 104.0) : 104.0;
        final inlineEdit = constraints.maxWidth >= 96 + 52 + pendingWidth + scaler.scale(14) * 3 + 12;
        final layout = (compact: compact, inlineEdit: inlineEdit, pendingWidth: pendingWidth);
        if (_layout != layout) {
          _data.update(columns: _columns(compact, inlineEdit, pendingWidth));
          if (_layout == null) _data.sort('pending', ascending: false);
          _layout = layout;
        }
        return Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          spacing: 8,
          children: [
            Div(
              style: .new(alignment: .centerStart),
              child: Checkbox<bool>.toggle(
                key: const Key('developers-only'),
                label: '只看开发成员',
                value: _developersOnly,
                onChanged: (value) => _refresh(developersOnly: value),
              ),
            ),
            Div(
              style: .new(
                vars: {
                  Tokens.table: AndroidTableThemeData(
                    styleBuilder: compact
                        ? (skin) => skin.copyWith(cellPadding: const EdgeInsets.symmetric(horizontal: 4))
                        : null,
                  ),
                },
              ),
              child: Table(controller: _data),
            ),
            ListenableBuilder(
              listenable: _data,
              builder: (context, _) {
                final selected = _data.selectedRowKeys.length;
                final hidden = selected - _data.selectedRowCount;
                return Wrap(
                  alignment: .spaceBetween,
                  crossAxisAlignment: .center,
                  spacing: 8,
                  children: [
                    Div(
                      child: hidden > 0
                          ? '已选 $selected 人，含隐藏 $hidden 人'
                          : inlineEdit
                          ? '已选 $selected 人，共 ${_data.data.length} 人'
                          : '已选 $selected/${_data.data.length}',
                    ),
                    Button(
                      variant: .text,
                      type: .primary,
                      disabled: selected == 0,
                      onTap: (_) => _data.unselectAll(),
                      child: '清除选择',
                    ),
                  ],
                );
              },
            ),
          ],
        );
      },
    ),
  );
}

/// 草稿与焦点跟随当前弹窗，旋转时只切换标签布局，不重新创建编辑器。
class _MemberEditor extends StatefulWidget {
  const _MemberEditor(this.draft);
  final Map<String, dynamic> draft;

  @override
  State<_MemberEditor> createState() => _MemberEditorState();
}

class _MemberEditorState extends State<_MemberEditor> {
  static const _roles = ['产品经理', '交互设计', '客户端开发', '服务端开发', '测试工程师'];
  final _form = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) => AndroidDialogConfirm(
    title: '编辑成员',
    confirmText: '保存',
    onConfirm: () => _form.currentState!.submit(),
    child: LayoutBuilder(
      builder: (context, box) {
        // 四字标签与五字角色都放得下时并排，横屏软键盘上方仍能辨认当前字段。
        final scaler = MediaQuery.textScalerOf(context);
        final labelWidth = scaler.scale(14) * 4 + 20;
        final inline = box.maxWidth >= labelWidth + scaler.scale(16) * 5 + 80;
        return Form(
          key: _form,
          model: widget.draft,
          labelWidth: inline ? labelWidth : null,
          labelPosition: !inline
              ? .top
              : Directionality.of(context) == .rtl
              ? .left
              : .right,
          rules: {
            'name': const [RequiredFormRule(message: '请输入姓名')],
            'pending': [
              const RequiredFormRule(message: '请输入待办数'),
              // 保存时以眼前的原始数量为准，不能在写回成员行时偷偷把 8.5 改为 9。
              RangeFormRule(
                min: 0,
                max: 99,
                message: '请输入 0 至 99 的整数',
                validator: (rule, value) => value is num && value % 1 == 0 && RangeFormRule.validate(rule, value),
              ),
            ],
          },
          child: Column(
            mainAxisSize: .min,
            children: [
              FormItem(
                label: '姓名',
                prop: 'name',
                child: Input(autofocus: true, themeData: AndroidInputThemeData(clearable: true), maxLength: 24),
              ),
              FormItem(
                label: '项目角色',
                prop: 'role',
                child: Select<String>(
                  options: [for (final role in _roles) SelectOption(value: role, label: role)],
                ),
              ),
              FormItem(
                label: '待办数',
                prop: 'pending',
                // 操作栏已有留白，末项下方只留 8。错误提示仍按实际行数增加高度。
                style: const .new(margin: .only(bottom: 8)),
                child: InputNumber(
                  themeData: AndroidInputThemeData(block: true),
                  min: 0,
                  max: 99,
                  precision: 0,
                  stepStrictly: true,
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
