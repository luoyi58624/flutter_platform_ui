import '../../official_widgets.dart' show IconData, Widget;

import 'label.dart' show ElLabelModel;

/// 带禁用标记的标签与值选项。
class ElOption extends ElLabelModel {
  const ElOption({super.label, super.value, this.disabled});

  /// 是否禁止用户激活此选项，仅 `true` 表示禁用。
  final bool? disabled;

  @override
  List<Object?> get props => [...super.props, disabled];
}

enum _ElMenuModelType { base, group, divider }

/// 菜单节点的基础模型。
class ElMenuModel extends ElOption {
  /// 默认的菜单项
  const ElMenuModel({super.label, super.value, super.disabled, this.leading, this.trailing, this.children})
    : _type = .base;

  /// 仅作为分组标志，供组件实现分组外观
  const ElMenuModel.group({super.label}) : _type = .group, leading = null, trailing = null, children = null;

  /// 分割线标志
  const ElMenuModel.divider() : _type = .divider, leading = null, trailing = null, children = null;

  final _ElMenuModelType _type;

  /// 定义前缀，支持 [IconData]、[Widget]
  final Object? leading;

  /// 定义后缀，支持 [IconData]、[Widget]
  final Object? trailing;

  /// 当前节点的子节点，null 表示没有子节点。
  final List<ElMenuModel>? children;

  bool get isGroup => _type == _ElMenuModelType.group;

  bool get isDivider => _type == _ElMenuModelType.divider;

  @override
  List<Object?> get props => [...super.props, children];

  /// 返回从根到匹配 [targetKey] 的节点路径。
  ///
  /// 默认比较节点的值。启用 [inherit] 时，用 [splitChar] 拼接沿途的非空值。
  static List<ElMenuModel> findKeyPath(
    List<ElMenuModel> list,
    Object targetKey, {
    bool inherit = false,
    String splitChar = '',
  }) {
    final path = <ElMenuModel>[];
    final values = <Object>[];

    bool find(List<ElMenuModel> nodes) {
      for (final node in nodes) {
        final value = node.value;
        path.add(node);
        if (inherit && value != null) values.add(value);
        if (value != null && (inherit ? values.join(splitChar) : value) == targetKey) return true;
        final children = node.children;
        if (children != null && find(children)) return true;
        if (inherit && value != null) values.removeLast();
        path.removeLast();
      }
      return false;
    }

    return find(list) ? path : [];
  }
}

/// 菜单树的路由路径转换。
extension ElMenuModelExt on List<ElMenuModel> {
  /// 将菜单节点的值转换为完整路由路径。
  ///
  /// 无值节点的子节点沿用 [parentPath]；保留分组、分割线、样式和事件。
  List<ElMenuModel> toFullPath({String? parentPath}) {
    return map((menu) {
      if (menu.isDivider || menu.isGroup) return menu;
      final value = menu.value;
      final currentPath = value == null ? null : _buildFullPath(parentPath, value.toString());
      return ElMenuModel(
        label: menu.label,
        value: currentPath,
        leading: menu.leading,
        trailing: menu.trailing,
        disabled: menu.disabled,
        children: menu.children?.toFullPath(parentPath: currentPath ?? parentPath),
      );
    }).toList();
  }

  String _buildFullPath(String? parentPath, String currentKey) {
    if (parentPath == null) return currentKey;
    return '$parentPath/$currentKey'.replaceAll(RegExp('/+'), '/');
  }
}
