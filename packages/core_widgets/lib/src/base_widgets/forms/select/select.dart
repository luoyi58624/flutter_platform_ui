import 'dart:async';
import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';

import '../../basic/button.dart' show Button;
import '../checkbox/index.dart';
import '../form/index.dart';
import '../input/index.dart';
import '../radio/index.dart';

part 'state.dart';
part 'panel.dart';
part 'caption.dart';

/// 选择器的扁平候选项。业务值必须唯一且非空，空值留给单选清除操作。
@immutable
class const SelectOption<T extends Object>({
  /// 候选列表内唯一的业务值。
  required final T value,

  /// 显示文字或自定义内容，缺省显示 [value]。
  final Object? label,

  /// 选项前缀，优先于默认选中标记。
  final Object? leading,

  /// 选项尾部的辅助内容。
  final Object? trailing,

  /// 禁用时仍显示已有选择，但不能通过键盘、指针或读屏提交此项。
  final bool disabled = false,

  /// 自定义 label 为 Widget 时，用它提供过滤和读屏文字。
  final String? searchText,
}) {
  /// 搜索和默认读屏使用的纯文本，不把 Widget.toString 当作用户文字。
  String get text => searchText ?? (label is String || label is num ? '$label' : '$value');
}

/// 候选的业务选择与键盘高亮彼此独立；禁用还包含多选数量限制。
@immutable
class const SelectOptionState<T extends Object>({
  /// 当前候选。
  required final SelectOption<T> option,

  /// 过滤后的行号。
  required final int index,

  /// 业务模型是否已包含该值。
  required final bool selected,

  /// 正在由键盘或指针定位的候选，不代表已选择。
  required final bool active,

  /// 合并只读、禁用及数量限制后的交互状态。
  required final bool disabled,
});

/// 自定义触发器可复用状态提供的焦点、搜索模型与键盘入口，不另建选中值。
typedef SelectTriggerBuilder<T extends Object> = Widget Function(BuildContext context, SelectState<T> state);

/// 基础下拉选择。单/多选和表单分别复用 RadioGroup、CheckboxGroup。
/// 搜索只改变候选，不隐式提交业务值；选择、清除、外部模型同步沿用基础值契约。
class Select<T extends Object> extends StatefulWidget {
  const Select({
    super.key,
    required this.options,
    this.value,
    this.modelValue,
    this.onChanged,
    this.searchable = false,
    this.clearable = false,
    this.clearLabel = 'Clear',
    this.disabled = false,
    this.readOnly = false,
    this.focusNode,
    this.autofocus = false,
    this.placeholder = '',
    this.semanticLabel,
    this.emptyText = 'No options',
    this.filter,
    this.triggerBuilder,
    this.style,
    this.icons,
    this.panelStyle,
    this.optionStyle,
    this.optionExtent = 48,
    this.menuMaxHeight = 320,
    this.menuWidth,
    this.placement,
    this.transition,
    this.onQueryChanged,
    this.onOpenChanged,
  }) : multiple = false,
       values = null,
       modelValues = null,
       onValuesChanged = null,
       min = null,
       max = null,
       assert(value == null || modelValue == null),
       assert(optionExtent > 0 && optionExtent < double.infinity),
       assert(menuMaxHeight > 0 && menuMaxHeight < double.infinity),
       assert(menuWidth == null || menuWidth > 0 && menuWidth < double.infinity);

  const Select.multi({
    super.key,
    required this.options,
    this.values,
    this.modelValues,
    this.onValuesChanged,
    this.min,
    this.max,
    this.searchable = false,
    this.clearable = false,
    this.clearLabel = 'Clear',
    this.disabled = false,
    this.readOnly = false,
    this.focusNode,
    this.autofocus = false,
    this.placeholder = '',
    this.semanticLabel,
    this.emptyText = 'No options',
    this.filter,
    this.triggerBuilder,
    this.style,
    this.icons,
    this.panelStyle,
    this.optionStyle,
    this.optionExtent = 48,
    this.menuMaxHeight = 320,
    this.menuWidth,
    this.placement,
    this.transition,
    this.onQueryChanged,
    this.onOpenChanged,
  }) : multiple = true,
       value = null,
       modelValue = null,
       onChanged = null,
       assert(values == null || modelValues == null),
       assert(optionExtent > 0 && optionExtent < double.infinity),
       assert(menuMaxHeight > 0 && menuMaxHeight < double.infinity),
       assert(menuWidth == null || menuWidth > 0 && menuWidth < double.infinity),
       assert(min == null || min >= 0),
       assert(max == null || max >= 0),
       assert(min == null || max == null || min <= max);

  /// 不可原地修改的候选快照，value 必须唯一。
  final List<SelectOption<T>> options;

  /// 单选初值/双向模型及变化回调。null 表示未选择。
  final T? value;
  final ValueNotifier<T?>? modelValue;
  final ValueChanged<T?>? onChanged;

  /// 多选初值/双向模型及变化回调，不修改调用方列表。
  final List<T>? values;
  final ValueNotifier<List<T>>? modelValues;
  final ValueChanged<List<T>>? onValuesChanged;

  /// 由构造函数确定的选择模式。
  final bool multiple;

  /// 多选交互的数量门禁；程序改模型不受此限制。
  final int? min, max;

  /// 搜索框保持主焦点和输入法，面板不抢焦点。
  final bool searchable;

  /// 显示独立清除按钮，清除不会打开或切换弹层。
  final bool clearable;

  /// 清除按钮的读屏名称，未配置平台图标时也作为按钮文字。
  final String clearLabel;

  /// 禁用不能聚焦；只读可以聚焦但不可打开或改值。
  final bool disabled, readOnly;

  /// 外部焦点由调用方释放，未传时由选择器持有。
  final FocusNode? focusNode;

  /// 初次显示时请求触发器或搜索框的焦点。
  final bool autofocus;

  /// 空值显示文案和组合框读屏名称。
  final String placeholder;
  final String? semanticLabel;

  /// 搜索无结果时仍展示该文案，不改变选中值。
  final Object emptyText;

  /// 默认按候选 text 忽略大小写包含匹配。
  final bool Function(SelectOption<T> option, String query)? filter;

  /// 自定义触发器，使用 [SelectState] 的同一套值、搜索和焦点管理。
  final SelectTriggerBuilder<T>? triggerBuilder;

  /// 各自替换触发器、面板和选项的默认外观；不影响弹层和虚拟列表的尺寸约束。
  final Style? style, panelStyle, optionStyle;

  /// 未指定时选中和展开标记使用平台图标，清除使用 [clearLabel]。
  final ({Object check, Object close, Object expand, Object collapse})? icons;

  /// 固定选项行高的下限；默认在文字缩放时至少为 scale(24)+24。
  final double optionExtent;

  /// 含品牌外壳与留白的面板高度上限；仍受安全视口与键盘避让限制。
  final double menuMaxHeight;

  /// 默认与触发器等宽，显式宽度仍被安全视口钳制。
  final double? menuWidth;

  /// 面板相对触发器的位置，默认沿阅读起始侧向下展开。
  final PopupPlacement? placement;

  /// 面板进退场动画，不影响选中值。
  final PopupTransition? transition;

  /// 用户修改搜索内容时通知；候选或模型刷新导致的回填不会触发。
  final ValueChanged<String>? onQueryChanged;

  /// 面板打开或关闭时通知。
  final ValueChanged<bool>? onOpenChanged;

  /// 品牌层只替换触发器，不复制值、搜索或键盘状态机。
  Widget buildTrigger(BuildContext context, SelectState<T> state) =>
      triggerBuilder?.call(context, state) ?? state.buildDefaultTrigger(context);

  /// 面板外壳不参与命令或焦点管理。
  Widget buildPanel(BuildContext context, Widget child) => Div(
    style:
        panelStyle ??
        const .new(
          padding: .symmetric(horizontal: 8),
          bgColor: .new(0xffffffff),
          color: .new(0xff24324a),
          border: .all(borderColor: .new(0xffc2cddd)),
          borderRadius: .all(.circular(8)),
          clipBehavior: .antiAlias,
        ),
    child: child,
  );

  /// 非编辑单选框可返回 [buildPanel] 中列表外的留白，让当前选项在触发器原位展开。
  /// 默认返回 null，沿用方向定位。显式 [placement]、没有匹配值、搜索和多选时不启用。
  EdgeInsetsGeometry? selectedItemInsets(BuildContext context) => null;

  /// 计算一个候选实际占用的高度。品牌可调整行密度；虚拟列表和键盘定位共用该结果。
  /// 结果必须是有限正数，并能容纳当前字号的文字、图标及内边距。
  double resolveOptionExtent(BuildContext context) =>
      math.max(optionExtent, (MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling).scale(24) + 24);

  /// 行外观与行装饰独立于基础激活入口。
  Style buildOptionStyle(BuildContext context, SelectOptionState<T> option) =>
      optionStyle ??
      .new(
        alignment: AlignmentDirectional.centerStart,
        userSelect: .none,
        cursor: SystemMouseCursors.click,
        bgColor: option.active ? const .new(0xfff4f7fc) : null,
        onSelected: const .new(color: .new(0xff2861dd), iconColor: .new(0xff2861dd), fontWeight: .w600),
        onDisabled: const .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
      );

  /// 装饰已经包含选择、键盘和语义的行，不要再创建激活入口。
  Widget decorateOption(BuildContext context, SelectOptionState<T> option, Div row) => row;

  /// 业务选中标记。只用背景色表示选中的品牌可返回 null；没有前缀时不再预留空列。
  Object? selectedMark(BuildContext context) => icons?.check ?? PlatformIcons.current.check;

  @override
  SelectState<T> createState() => SelectState<T>();
}
