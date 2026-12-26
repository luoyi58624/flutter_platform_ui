import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/widgets.dart';

/// 重读和更新基准共用的 13 键输入；只有首键的值随场景变化。
class VarPalette {
  VarPalette(int value) : vars = {for (final key in keys) key: key == #textColor ? value : 0};

  static const keys = [
    #textColor,
    #dividerColor,
    #iconColor,
    #bgColor,
    #cardColor,
    #white,
    #black,
    #primary,
    #secondary,
    #success,
    #info,
    #warning,
    #error,
  ];

  final Map<Object, int> vars;
  late final style = Style(vars: vars);
}

/// Flutter 整表订阅：任一键变化都会通知全部订阅者。
class VarTable extends InheritedWidget {
  const VarTable(this.vars, {super.key, required super.child});

  final Map<Object, int> vars;

  @override
  bool updateShouldNotify(VarTable oldWidget) => !mapEquals(oldWidget.vars, vars);
}

/// Flutter 按键订阅：以变量键作为 aspect，不额外维护倒排索引。
class VarModel extends InheritedModel<Object> {
  const VarModel(this.vars, {super.key, required super.child});

  final Map<Object, int> vars;

  @override
  bool updateShouldNotify(VarModel oldWidget) => !mapEquals(oldWidget.vars, vars);

  @override
  bool updateShouldNotifyDependent(VarModel oldWidget, Set<Object> dependencies) {
    for (final key in dependencies) {
      if (oldWidget.vars[key] != vars[key]) return true;
    }
    return false;
  }
}
