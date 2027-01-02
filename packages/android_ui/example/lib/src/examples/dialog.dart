import 'package:core_widgets/base_widgets.dart' show DialogActions;

import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 对话框通过路由交付结果，取消或点击遮罩不提交选择草稿。
class DialogExample extends StatefulWidget {
  const DialogExample({super.key});

  @override
  State<DialogExample> createState() => _DialogExampleState();
}

class _DialogExampleState extends State<DialogExample> {
  String _name = '旅行计划';
  String _city = '杭州';
  String _access = '仅自己可见';
  List<String> _albums = [];

  Future<void> _confirm() async {
    final deleted = await AndroidDialogConfirm.show(
      context,
      title: '删除照片？',
      confirmText: '删除',
      onConfirm: () async {
        await Future<void>.delayed(Duration(milliseconds: 600));
        return true;
      },
      child: '照片将在回收站中保留 30 天。',
    );
    if (mounted && deleted) AndroidMessage.show(context, '已删除');
  }

  Future<void> _createAlbum() async {
    // 草稿只属于本次弹窗。创建和键盘提交走同一个确认入口，不能只读最近一次 onChanged。
    final form = GlobalKey<FormState>();
    final draft = {'name': ''};
    final accepted = await AndroidDialogConfirm.show(
      context,
      title: '新建相册',
      confirmText: '创建',
      onConfirm: () => form.currentState!.submit(),
      child: Form(
        key: form,
        model: draft,
        rules: const {
          'name': [RequiredFormRule(message: '相册名称不能为空')],
        },
        child: Div(
          style: const .new(vars: {Tokens.input: AndroidInputThemeData(compact: true)}),
          child: FormItem(
            prop: 'name',
            child: Builder(
              builder: (context) => Input(
                placeholder: '相册名称',
                autofocus: true,
                themeData: AndroidInputThemeData(clearable: true),
                onSubmitted: (_) => DialogActions.of(context).confirm(),
              ),
            ),
          ),
        ),
      ),
    );
    if (mounted && accepted) {
      setState(() => _name = draft['name']!.trim());
      AndroidMessage.show(context, '已创建 $_name');
    }
  }

  /// 选择项只更新路由内的草稿，完成按钮才取当前值；Esc 和遮罩仍返回 null。
  Widget _actions<T>(BuildContext context, T Function() read) => Wrap(
    alignment: .end,
    spacing: 8,
    children: [
      Button(variant: .text, onTap: (_) => Navigator.pop(context), child: '取消'),
      Button(variant: .text, type: .primary, onTap: (_) => Navigator.pop(context, read()), child: '完成'),
    ],
  );

  Future<void> _chooseCity() async {
    const cities = ['杭州', '上海', '成都', '青岛', '厦门', '北京', '大理', '广州'];
    var draft = _city;
    final result = await Dialog.show<String>(
      context,
      builder: (context) => Dialog(
        title: '选择城市',
        footer: _actions(context, () => draft),
        child: RadioGroup<String>(
          value: draft,
          onChanged: (city) => draft = city!,
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [
              for (final city in cities)
                Radio<String>(
                  value: city,
                  label: city,
                  style: const .new(alignment: AlignmentDirectional.centerStart),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted && result != null) {
      setState(() => _city = result);
      AndroidMessage.show(context, result);
    }
  }

  Future<void> _chooseAlbums() async {
    var draft = List<String>.of(_albums);
    final result = await Dialog.show<List<String>>(
      context,
      builder: (context) => Dialog(
        title: '选择相册',
        footer: _actions(context, () => draft),
        child: CheckboxGroup<String>(
          value: draft,
          onChanged: (value) => draft = value,
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [
              for (final album in ['旅行计划', '周末街拍', '收藏'])
                Checkbox<String>(
                  value: album,
                  label: album,
                  style: const .new(alignment: AlignmentDirectional.centerStart),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted && result != null) {
      setState(() => _albums = result);
      if (result.isNotEmpty) AndroidMessage.show(context, result.join('、'));
    }
  }

  Future<void> _chooseAccess() async {
    final result = await Dialog.show<String>(
      context,
      builder: (context) => PopScope<String>(
        canPop: false,
        child: Dialog(
          title: '谁可以查看？',
          footer: Wrap(
            alignment: .end,
            children: [Button(variant: .text, onTap: (_) => Navigator.pop(context), child: '取消')],
          ),
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            spacing: 8,
            children: [
              for (final option in ['仅自己可见', '团队成员', '获得链接的人'])
                Button(
                  type: option == _access ? .primary : null,
                  variant: option == _access ? .flat : .outline,
                  onTap: (_) => Navigator.pop(context, option),
                  child: option,
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted && result != null) setState(() => _access = result);
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '相册与权限',
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        Div(child: '城市：$_city'),
        Div(child: _albums.isEmpty ? '尚未选择相册' : '相册：${_albums.join('、')}'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Button(variant: .outline, onTap: (_) => _confirm(), child: '确认'),
            Button(variant: .outline, onTap: (_) => _chooseCity(), child: '单选'),
            Button(variant: .outline, onTap: (_) => _chooseAlbums(), child: '多选'),
          ],
        ),
        Divider(),
        Div(child: '新相册：$_name'),
        Div(child: '可见范围：$_access'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Button(variant: .outline, onTap: (_) => _createAlbum(), child: '新建相册'),
            Button(variant: .text, onTap: (_) => _chooseAccess(), child: '自定义权限'),
          ],
        ),
      ],
    ),
  );
}
