import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _Node extends ElMenuModel {
  const _Node({super.label, super.value, super.disabled, super.children});
}

void main() {
  test('空子节点视为叶子，继续搜索后续兄弟节点', () {
    const leaf = _Node(value: 'leaf');
    const target = _Node(value: 'target');
    const root = _Node(value: 'root', children: [leaf, target]);
    expect(ElMenuModel.findKeyPath([root], 'target'), [root, target]);
    expect(ElMenuModel.findKeyPath([root], 'missing'), isEmpty);
    expect(ElMenuModel.findKeyPath([leaf], 'leaf'), [leaf]);
  });

  test('拼接路径回溯时清理未命中的分支，跳过空值节点', () {
    const target = _Node(value: 'target');
    const root = _Node(
      value: 'root',
      children: [
        _Node(value: 'other'),
        _Node(children: [target]),
      ],
    );
    expect(ElMenuModel.findKeyPath([root], 'root/target', inherit: true, splitChar: '/'), [
      root,
      root.children![1],
      target,
    ]);
  });

  test('迁出的选项保留字段比较，禁用和子节点参与相等性', () {
    expect(const ElOption(label: '选项', value: 1), const ElOption(label: '选项', value: 1));
    expect(const ElOption(value: 1, disabled: true), isNot(const ElOption(value: 1, disabled: false)));
    expect(const _Node(value: 1, disabled: true), isNot(const _Node(value: 1, disabled: false)));
    expect(const _Node(children: [_Node(value: 1)]), const _Node(children: [_Node(value: 1)]));
    expect(const _Node(children: [_Node(value: 1)]), isNot(const _Node(children: [_Node(value: 2)])));
  });
  test('嵌套模型递归比较子节点，顺序和字段变化均影响结果', () {
    final first = _Node(label: '根', children: [_Node(value: 1), _Node(value: 2)]);
    final second = _Node(label: '根', children: [_Node(value: 1), _Node(value: 2)]);
    expect(first == second, isTrue);
    expect(first.hashCode, second.hashCode);
    expect(first == const _Node(label: '其他', children: [_Node(value: 1), _Node(value: 2)]), isFalse);
    expect(first == const _Node(label: '根', children: [_Node(value: 2), _Node(value: 1)]), isFalse);
    expect(first == const _Node(label: '根', children: [_Node(value: 1)]), isFalse);
    final nested = _Node(
      children: [
        _Node(children: [_Node(value: 1)]),
      ],
    );
    expect(
      nested ==
          const _Node(
            children: [
              _Node(children: [_Node(value: 2)]),
            ],
          ),
      isFalse,
    );
  });

  test('子节点集合变化后重新计算比较和哈希', () {
    final children = <_Node>[];
    final model = _Node(children: children);
    final originalHash = model.hashCode;
    children.add(const _Node(value: 1));
    final expected = _Node(children: [_Node(value: 1)]);
    expect(model == expected, isTrue);
    expect(model.hashCode, expected.hashCode);
    expect(model.hashCode, isNot(originalHash));
    expect(model == const _Node(), isFalse);
    expect(model == model, isTrue);
  });

  test('嵌套模型保留字符串表示', () {
    expect(const _Node(label: '根', children: []).toString(), '_Node(根, null, null, [])');
  });
}
