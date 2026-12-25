import 'package:core_widgets/core_widgets.dart' as core show Scroll;
import 'package:core_widgets/core_widgets.dart' hide Scroll;

import 'refresh/android.dart';
import 'refresh/ios.dart';

/// 三种滚动入口共享平台刷新外观，不修改内核其它滚动实例。
class Scroll extends core.Scroll {
  const Scroll({
    super.key,
    required super.children,
    super.controller,
    super.onRefresh,
    super.refresher,
    super.refreshController,
    super.physics,
    super.scrollDirection,
    super.reverse,
    super.padding,
    super.spacing,
    super.clipBehavior,
    super.primary,
    super.scrollBehavior,
    super.dragStartBehavior,
    super.keyboardDismissBehavior,
    super.restorationId,
    super.semanticChildCount,
    super.hitTestBehavior,
    super.viewportDecorator,
  });

  const Scroll.single({
    super.key,
    super.child,
    super.controller,
    super.onRefresh,
    super.refresher,
    super.refreshController,
    super.physics,
    super.scrollDirection,
    super.reverse,
    super.padding,
    super.clipBehavior,
    super.primary,
    super.scrollBehavior,
    super.dragStartBehavior,
    super.keyboardDismissBehavior,
    super.restorationId,
    super.hitTestBehavior,
    super.viewportDecorator,
  }) : super.single();

  const Scroll.sliver({
    super.key,
    required super.slivers,
    super.center,
    super.controller,
    super.onRefresh,
    super.refresher,
    super.refreshController,
    super.physics,
    super.scrollDirection,
    super.reverse,
    super.shrinkWrap,
    super.scrollCacheExtent,
    super.clipBehavior,
    super.primary,
    super.scrollBehavior,
    super.dragStartBehavior,
    super.keyboardDismissBehavior,
    super.restorationId,
    super.semanticChildCount,
    super.hitTestBehavior,
    super.anchor,
    super.paintOrder,
    super.viewportDecorator,
  }) : super.sliver();

  @override
  Refresher buildDefaultRefresher(BuildContext context) {
    final behavior = Scrollable.maybeOf(context)?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidRefresher(),
      _ => const IosRefresher(),
    };
  }
}
