import 'package:flutter/foundation.dart' show listEquals;

import 'widgets/demo_imports.dart';
import 'widgets/my_card.dart';

/// 版本发布只有一个负责团队，已经负责的团队不重复计入协作名额。
class SelectExample extends StatefulWidget {
  const SelectExample({super.key});

  @override
  State<SelectExample> createState() => _SelectExampleState();
}

class _SelectExampleState extends State<SelectExample> {
  static const _teams = [
    SelectOption(value: '产品设计'),
    SelectOption(value: '研发'),
    SelectOption(value: '质量保证'),
    SelectOption(value: '市场推广'),
    SelectOption(value: '运营'),
    SelectOption(value: '用户支持', disabled: true, trailing: Icons.lock_outline),
  ];
  static const _initial = ['产品设计', '质量保证'];
  String? _lead = '研发';
  final _partners = ValueNotifier<List<String>>(_initial);

  void _assign(String? team) {
    if (team == _lead) return;
    setState(() => _lead = team);
    if (_partners.value.contains(team)) {
      _partners.value = _partners.value.where((t) => t != team).toList();
    }
  }

  void _reset() {
    _assign('研发');
    _partners.value = _initial;
  }

  @override
  void dispose() {
    _partners.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final candidates = _teams.where((team) => team.value != _lead).toList();
    return MyCard(
      title: '版本发布',
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 12,
        children: [
          Row(
            children: [
              const Expanded(child: Text('负责团队')),
              ValueListenableBuilder(
                valueListenable: _partners,
                builder: (_, teams, _) => Button(
                  key: const Key('teams-reset'),
                  variant: .text,
                  type: .primary,
                  disabled: _lead == '研发' && listEquals(teams, _initial),
                  onTap: (_) => _reset(),
                  child: '重置',
                ),
              ),
            ],
          ),
          Select<String>(
            key: const Key('teams-lead'),
            semanticLabel: '负责团队',
            placeholder: '搜索团队',
            emptyText: '没有匹配团队',
            options: _teams,
            value: _lead,
            onChanged: _assign,
            searchable: true,
            clearable: true,
          ),
          const SizedBox(height: 16, child: Center(child: Divider())),
          Row(
            children: [
              const Expanded(child: Text('协作团队')),
              ValueListenableBuilder(
                valueListenable: _partners,
                builder: (_, teams, _) => Text('${teams.length} / 3', style: .new(direction: .ltr)),
              ),
            ],
          ),
          Select<String>.multi(
            key: const Key('teams-partners'),
            semanticLabel: '协作团队，最多三项',
            placeholder: '选择协作团队',
            emptyText: '没有匹配团队',
            options: candidates,
            modelValues: _partners,
            max: 3,
            clearable: true,
            searchable: true,
          ),
          // 关闭标签和下拉勾选直接共享一个模型，窄屏无须看被截断的长摘要来移除某一项。
          TagGroup<String>.closable(
            modelValue: _partners,
            children: [
              for (final team in candidates)
                if (!team.disabled)
                  Tag(
                    label: team.value,
                    style: .new(
                      vars: {Tokens.tag: AndroidTagThemeData(type: .primary, closeSemanticLabel: '移除${team.value}')},
                    ),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}
