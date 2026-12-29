import 'package:core_widgets/base_widgets.dart' show Divider, ListGroup, ListTile;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// 手机设置式分组。整组共用圆角，按压底色只覆盖当前行。
class MobileSettingGroup extends StatelessWidget {
  const MobileSettingGroup({super.key, required this.children});

  /// 组内的设置项，末项下方不画分割线。
  final List<Widget> children;

  static const _leadingWidth = 56.0;

  @override
  Widget build(BuildContext context) => Div(
    style: .new(borderRadius: .circular(16), clipBehavior: .hardEdge),
    child: ListGroup(
      leadingWidth: _leadingWidth,
      divider: const Padding(
        padding: .only(left: _leadingWidth, right: 16),
        child: Divider(thickness: .5, color: .new(0xffe7e7ea)),
      ),
      itemStyle: .new(
        padding: const .only(top: 16, bottom: 16, right: 16),
        fontSize: 15,
        fontWeight: .w500,
        bgColor: const .new(0xffffffff),
        cursor: SystemMouseCursors.click,
        onHover: const .new(bgColor: .new(0xfff4f4f6)),
        onFocusVisible: const .new(bgColor: .new(0xffe4edff)),
        // 是否进入按压态由外层 Scroll 判定；确认后立即着色，只在释放时淡出。
        onTap: const .new(bgColor: .new(0xffe9e9eb), transition: []),
        transition: MediaQuery.disableAnimationsOf(context)
            ? const []
            : const [.field(.bgColor, .new(milliseconds: 150))],
      ),
      children: children,
    ),
  );
}

/// 带彩色图标、可选右侧说明和前进箭头的设置项。
class MobileSettingTile extends StatelessWidget {
  const MobileSettingTile({super.key, required this.icon, required this.title, this.value, required this.onTap});

  /// 左侧图标，普通行使用 24 像素。
  final Widget icon;

  /// 设置项名称。空间不足时优先给标题留位置。
  final String title;

  /// 靠右显示的简短说明，如快捷键。
  final String? value;

  /// 点击整行、键盘或读屏激活时执行的操作。
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: icon,
    title: Row(
      mainAxisAlignment: .spaceBetween,
      children: [
        Flexible(
          child: Div(
            semantics: .new(label: title),
            child: title,
          ),
        ),
        if (value != null)
          Flexible(
            child: Div(
              style: const .new(
                fontSize: 14,
                fontWeight: .w400,
                color: .new(0xff727277),
                maxLines: 1,
                textOverflow: .ellipsis,
              ),
              child: value,
            ),
          ),
      ],
    ),
    trailing: const Padding(
      padding: .only(left: 8),
      child: Icon.svg(
        '<svg viewBox="0 0 24 24"><path d="m9 5 7 7-7 7" fill="none" stroke="currentColor" '
        'stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>',
        size: 16,
        color: .new(0xffa6a6aa),
      ),
    ),
    onTap: (_) => onTap(),
  );
}
