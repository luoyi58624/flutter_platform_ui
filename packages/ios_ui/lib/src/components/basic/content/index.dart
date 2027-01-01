import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../../app/index.dart';
import '../../skin/index.dart';

/// 图文标签的布局。仅图标模式仍保留文字的读屏名称。
enum IosLabelStyle { titleAndIcon, titleOnly, iconOnly }

/// 行内图标和名称，在工具栏、列表和按钮内继承字号与颜色。
///
/// 图标从阅读起始侧排列。自定义标题或纯图标模式请提供 [semanticLabel]。
class const IosLabel({
  super.key,

  /// 文字或自定义标题。
  required final Object title,

  /// 图标。
  required final Widget icon,

  /// 图文排列方式。
  final IosLabelStyle style = .titleAndIcon,

  /// 显式读屏名称。
  final String? semanticLabel,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final name = semanticLabel ?? (style == .iconOnly && title is String ? title as String : null);
    final text = Div(
      style: const .new(maxLines: 1, textOverflow: .ellipsis),
      child: title,
    );
    final content = switch (style) {
      .iconOnly => icon,
      .titleOnly => text,
      .titleAndIcon => Row(
        mainAxisSize: .min,
        spacing: 7,
        children: [
          ExcludeSemantics(child: icon),
          Flexible(child: text),
        ],
      ),
    };
    return name == null
        ? content
        : Div(
            semantics: .new(label: name),
            child: ExcludeSemantics(child: content),
          );
  }
}

/// 内容为空、找不到结果或请求失败时的占位视图，不占用路由或滚动控制器。
class const IosContentUnavailableView({
  super.key,

  /// 标题、说明、装饰图或图标。
  required final Object title,
  final Object? description,
  final Widget? image,

  /// 重试、筛选等操作，空间不足时换行。
  final List<Widget> actions = const [],
}) extends StatelessWidget {
  /// 搜索无结果的预设。自定义标题、说明或插图使用普通构造器。
  const IosContentUnavailableView.search({Key? key, String query = '', List<Widget> actions = const []})
    : this(
        key: key,
        title: '没有搜索结果',
        description: query == '' ? '试试其他关键词。' : '找不到与“$query”匹配的内容。',
        image: _search,
        actions: actions,
      );

  static const _search = Icon.svg(
    '<svg viewBox="0 0 48 48" fill="none" stroke="currentColor" stroke-width="4.2">'
    '<circle cx="20" cy="20" r="14"/><path d="m30 30 12 12" stroke-linecap="round"/></svg>',
  );

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final secondary = IosColors.secondaryLabel.resolveFrom(context);
    final body = Div(
      style: const .new(maxWidth: 420, padding: .all(24), textAlign: .center),
      child: Column(
        mainAxisSize: .min,
        children: [
          if (image != null)
            ExcludeSemantics(
              child: Div(
                style: .new(iconColor: secondary, iconSize: skin.emptyIconSize, padding: const .only(bottom: 14)),
                child: image,
              ),
            ),
          Div(
            semantics: const .new(header: true),
            style: .new(fontSize: skin.emptyTitleSize, fontWeight: .w700, textAlign: .center),
            child: title,
          ),
          if (description != null)
            Div(
              style: .new(
                fontSize: 15,
                color: secondary,
                lineHeight: 1.4,
                textAlign: .center,
                padding: const .only(top: 6),
              ),
              child: description,
            ),
          if (actions.isNotEmpty)
            Padding(
              padding: const .only(top: 18),
              child: Wrap(alignment: .center, spacing: 10, runSpacing: 8, children: actions),
            ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (!box.hasBoundedHeight) return Center(heightFactor: 1, child: body);
        // 矮窗口与大字号下允许滚到重试按钮，不压缩插画和文字。
        return Center(
          child: Scroll.single(primary: false, child: Center(heightFactor: 1, child: body)),
        );
      },
    );
  }
}
