import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _Node extends ElMenuModel {
  const _Node({super.value, super.children});
}

void main() {
  test('递归转换具体子类的路径，空值节点沿用父路径，叶子保留 null', () {
    const nodes = [
      _Node(
        value: 'root/',
        children: [
          _Node(children: [_Node(value: '/leaf')]),
        ],
      ),
    ];
    final result = nodes.toFullPath(parentPath: '/app/');
    expect(result.single.value, '/app/root/');
    final middle = result.single.children!.single;
    expect(middle.value, isNull);
    final leaf = middle.children!.single;
    expect(leaf.value, '/app/root/leaf');
    expect(leaf.children, isNull);
    expect(nodes.single.value, 'root/');
  });

  test('转换保留现有属性，分组和分割线原样保留', () {
    final item = ElMenuModel(label: '菜单', value: 'page', disabled: true, leading: '前缀', trailing: '后缀');
    const group = ElMenuModel.group(label: '分组');
    const divider = ElMenuModel.divider();
    final result = [item, group, divider].toFullPath(parentPath: '/app');
    final converted = result.first;
    expect(converted.value, '/app/page');
    expect(converted.label, item.label);
    expect(converted.disabled, isTrue);
    expect(converted.leading, item.leading);
    expect(converted.trailing, item.trailing);
    expect(result[1], same(group));
    expect(result[2], same(divider));
  });
}
