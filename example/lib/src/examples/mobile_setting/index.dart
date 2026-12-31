import 'package:core_widgets/base_widgets.dart' show Divider, ListGroup, ListTile;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// 对应 el 移动端的普通列表组。白底与圆角由组绘制，行只叠加按压色。
class MobileSettingGroup extends StatelessWidget {
  const MobileSettingGroup(this.children, {super.key});

  /// 相邻两行间绘制缩进的分割线，末行不绘制。
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Div(
      style: .new(bgColor: const .new(0xffffffff), borderRadius: .circular(16), clipBehavior: .hardEdge),
      child: ListGroup(
        spacing: 12,
        divider: const Padding(
          padding: .symmetric(horizontal: 16),
          child: Divider(thickness: .5, color: .new(0xffe0e0e0)),
        ),
        itemStyle: .new(
          padding: const .all(16),
          fontSize: 15,
          fontWeight: .w500,
          cursor: SystemMouseCursors.click,
          onHover: const .new(bgColor: .new(0xfff4f4f6)),
          onFocusVisible: const .new(bgColor: .new(0xffe4edff)),
          onTap: const .new(bgColor: .new(0xffe0e0e0)),
          transition: reduced ? const [] : const [.field(.bgColor, .new(milliseconds: 150))],
        ),
        children: children,
      ),
    );
  }
}

/// 普通设置行只显示标题和前进箭头，宽屏可以附带说明。
class const MobileSettingTile({
  super.key,
  required final String title,
  final String? value,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  static const _arrow = Icon.svg(
    '<svg viewBox="0 0 24 24"><path d="m9 5 7 7-7 7" fill="none" stroke="currentColor" '
    'stroke-width="2.25" stroke-linecap="round" stroke-linejoin="round"/></svg>',
    size: 20,
    color: .new(0xff626874),
  );

  @override
  Widget build(BuildContext context) => ListTile(
    title: Div(
      semantics: .new(label: title),
      child: title,
    ),
    trailing: value == null
        ? _arrow
        : Row(
            mainAxisSize: .min,
            spacing: 12,
            children: [
              Div(
                style: const .new(
                  maxWidth: 256,
                  fontSize: 14,
                  fontWeight: .w400,
                  color: .new(0xff626874),
                  maxLines: 1,
                  textOverflow: .ellipsis,
                ),
                child: value,
              ),
              _arrow,
            ],
          ),
    onTap: (_) => onTap(),
  );
}
