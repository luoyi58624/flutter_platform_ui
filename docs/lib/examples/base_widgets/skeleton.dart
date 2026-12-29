import 'package:core_widgets/base_widgets.dart'
    show Button, LoadingWidget, Skeleton;
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/widget_previews.dart' show Preview;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;

import '../cores/start.dart' show CoreExample;

/// Keep loaded content under a skeleton.
@Preview(
  name: 'Keep loaded content under a skeleton',
  group: 'Base widgets',
  size: .new(640, 262),
)
Widget baseSkeleton() => const CoreExample(child: BaseSkeletonExample());

/// Keep loaded content under a skeleton.
class const BaseSkeletonExample({super.key}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    // #region usage
    final busy = useState(false);

    Future<void> reload() async {
      busy.value = true;
      await Future<void>.delayed(const .new(milliseconds: 1200));
      if (context.mounted) busy.value = false;
    }

    return SizedBox(
      width: 300,
      child: Column(
        mainAxisSize: .min,
        spacing: 18,
        children: [
          ProfileSkeleton(
            loading: busy.value,
            initials: 'JL',
            details: 'Jo Lee\nProduct design',
          ),
          ReloadButton(loading: busy.value, onPressed: reload),
        ],
      ),
    );
    // #endregion usage
  }
}

// #region implementation
/// Reserve enough space for either the skeleton or the profile.
class const ProfileSkeleton({
  super.key,
  required final bool loading,
  required final String initials,
  required final String details,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 98,
    child: Center(
      child: Skeleton(
        avatar: true,
        rows: 2,
        loading: loading,
        color: const .new(0xffcad8eb),
        child: Row(
          spacing: 14,
          children: [
            Div(
              style: .new(
                width: 42,
                height: 42,
                borderRadius: .circular(21),
                alignment: .center,
                bgColor: const .new(0xff285ac9),
                color: const .new(0xffffffff),
              ),
              child: initials,
            ),
            Expanded(child: Div(child: details)),
          ],
        ),
      ),
    ),
  );
}

/// Disable the button while the loading glyph spins.
class const ReloadButton({
  super.key,
  required final bool loading,
  required final VoidCallback onPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Button(
    disabled: loading,
    onTap: (_) => onPressed(),
    child: Row(
      mainAxisSize: .min,
      spacing: 10,
      children: [
        LoadingWidget(
          enabled: loading,
          duration: const .new(milliseconds: 700),
          child: const Div(style: .new(fontSize: 22), child: '+'),
        ),
        Div(child: loading ? 'Loading...' : 'Reload'),
      ],
    ),
  );
}
// #endregion implementation
