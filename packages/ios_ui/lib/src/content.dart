import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import 'components.dart';
import 'theme.dart';

/// 图文标签的布局。仅图标模式仍保留文字的读屏名称。
enum CupertinoLabelStyle { titleAndIcon, titleOnly, iconOnly }

/// 行内图标和名称，在工具栏、列表和按钮内继承字号与颜色。
class CupertinoLabel extends StatelessWidget {
  /// 图标从阅读起始侧排列。自定义标题或纯图标模式请提供 [semanticLabel]。
  const CupertinoLabel({
    super.key,
    required this.title,
    required this.icon,
    this.style = .titleAndIcon,
    this.spacing = 7,
    this.semanticLabel,
  }) : assert(spacing >= 0);

  /// 文字或自定义标题。
  final Object title;

  /// 图标。
  final Widget icon;

  /// 图文排列方式和间距。
  final CupertinoLabelStyle style;
  final double spacing;

  /// 显式读屏名称。
  final String? semanticLabel;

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
        spacing: spacing,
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
class CupertinoContentUnavailableView extends StatelessWidget {
  /// [actions] 适合传入刷新按钮或筛选入口。
  const CupertinoContentUnavailableView({
    super.key,
    required this.title,
    this.description,
    this.image,
    this.actions = const [],
    this.padding = const .all(24),
  }) : _query = null;

  /// 搜索结果为空。未提供 [description] 时根据搜索词生成说明。
  const CupertinoContentUnavailableView.search({
    super.key,
    String this._query = '',
    this.title = '没有搜索结果',
    this.description,
    this.image = _search,
    this.actions = const [],
    this.padding = const .all(24),
  });

  final String? _query;

  /// 标题、说明、装饰图或图标。
  final Object title;
  final Object? description;
  final Widget? image;

  /// 一组可选操作，宽度不足时换行。
  final List<Widget> actions;

  /// 整体留白。
  final EdgeInsetsGeometry padding;

  static const _search = Icon.svg(
    '<svg viewBox="0 0 48 48" fill="none" stroke="currentColor" stroke-width="4.2">'
    '<circle cx="20" cy="20" r="14"/><path d="m30 30 12 12" stroke-linecap="round"/></svg>',
  );

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final detail =
        description ??
        (_query == null
            ? null
            : _query.isEmpty
            ? '试试其他关键词。'
            : '找不到与“$_query”匹配的内容。');
    final body = Div(
      style: .new(maxWidth: 420, padding: padding, textAlign: .center),
      child: Column(
        mainAxisSize: .min,
        children: [
          if (image != null)
            ExcludeSemantics(
              child: Div(
                style: .new(iconColor: secondary, iconSize: modern ? 56 : 50, padding: const .only(bottom: 14)),
                child: image,
              ),
            ),
          Div(
            semantics: const .new(header: true),
            style: .new(fontSize: modern ? 23 : 21, fontWeight: .w700, textAlign: .center),
            child: title,
          ),
          if (detail != null)
            Div(
              style: .new(
                fontSize: 15,
                color: secondary,
                lineHeight: 1.4,
                textAlign: .center,
                padding: const .only(top: 6),
              ),
              child: detail,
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
