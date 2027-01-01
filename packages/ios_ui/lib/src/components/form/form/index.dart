import 'package:core_widgets/base_widgets.dart'
    show Form, FormItemState, FormItemThemeData, FormLabelPosition, FormState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../app/index.dart';
import '../../data/list_section/index.dart';
import '../../skin/index.dart';

/// 表单内部的焦点按字段顺序移动。注册、校验和提交仍在同一个表单中。
class IosFormState extends FormState {
  @override
  Widget build(BuildContext context) => FocusTraversalGroup(child: super.build(context));
}

/// 窄屏和大字体下移到顶部，方向变化时保留原字段、焦点和编辑草稿。
class IosFormItemState extends FormItemState {
  @override
  Widget build(BuildContext context) {
    final form = Form.configurationOf(context)?.widget;
    final width = widget.labelWidth ?? form?.labelWidth ?? 100;
    final position = widget.labelPosition ?? form?.labelPosition ?? FormLabelPosition.left;
    final large = MediaQuery.textScalerOf(context).scale(17) > 22;
    return LayoutBuilder(
      builder: (context, bounds) =>
          buildFormItem(context, position: large || bounds.maxWidth < width + 128 ? .top : position, labelWidth: width),
    );
  }

  @override
  FormItemThemeData buildDefaultStyle(FormLabelPosition position) {
    final base = super.buildDefaultStyle(position);
    return .new(
      style: Style(
        padding: const .symmetric(horizontal: 16, vertical: 6),
        minHeight: ControlSkin.of(context).formRowHeight,
        fontSize: 17,
      ).merge(base.style),
      labelStyle: Style(
        padding: position == .top ? const EdgeInsets.only(bottom: 4) : const EdgeInsetsDirectional.only(end: 4),
      ).merge(base.labelStyle),
      errorStyle: Style(color: IosColors.systemRed.resolveFrom(context), fontSize: 13).merge(base.errorStyle),
    );
  }
}

/// 将表单行组织为整宽或内缩分组。本身不创建滚动视口，也不会隔离外层表单模型。
class IosFormSection extends StatelessWidget {
  /// 整宽分组。
  const IosFormSection({super.key, required this.children, this.header, this.footer, this.style}) : _inset = false;

  /// 内缩圆角分组。
  const IosFormSection.insetGrouped({super.key, required this.children, this.header, this.footer, this.style})
    : _inset = true;

  final bool _inset;

  /// 可混用表单行、输入行和自定义内容。
  final List<Widget> children;

  /// 区块名称、补充说明和额外样式。
  final Object? header, footer;
  final Style? style;

  @override
  Widget build(BuildContext context) {
    final section = _inset ? IosListSection.insetGrouped : IosListSection.new;
    return FocusTraversalGroup(
      child: section(header: header, footer: footer, style: style, children: children),
    );
  }
}
