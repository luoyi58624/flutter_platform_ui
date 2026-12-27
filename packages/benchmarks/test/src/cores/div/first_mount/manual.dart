import 'package:core_widgets/cores.dart' show RenderDiv;
import 'package:core_widgets/style.dart' show ResolvedStyle;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'cases.dart';
import 'profile.dart' show runProfile;

/// 只比较真实宿主总成本。RenderProxyBox 改变了树结构，差值不代表解析器耗时。
Future<void> main() => runProfile(manual: SnapshotHost.batch);

/// 宿主管理物理父子关系，不创建 DivElement 或事件入口。
class SnapshotHost extends LeafRenderObjectWidget {
  const SnapshotHost(this.style, {super.key});

  final ResolvedStyle style;

  /// 与 [MountCase] 定尺寸复用组完全相同的几何和颜色。
  static Widget batch(MountCase scene, int count) {
    final value = switch (scene) {
      .size => const SnapshotHost(
        .new(
          box: .new(width: .pixels(48), height: .pixels(8)),
        ),
      ),
      .color => const SnapshotHost(
        .new(
          box: .new(width: .pixels(48), height: .pixels(8), bgColor: MountCase.ink),
        ),
      ),
      _ => throw ArgumentError.value(scene),
    };
    return Wrap(direction: .vertical, children: List<Widget>.filled(count, value));
  }

  @override
  RenderProxyBox createRenderObject(BuildContext context) => .new(RenderDiv.resolved(style));

  @override
  void updateRenderObject(BuildContext context, RenderProxyBox renderObject) {
    (renderObject.child! as RenderDiv).applyStyle(style);
  }

  @override
  void didUnmountRenderObject(RenderProxyBox renderObject) {
    final box = renderObject.child!;
    renderObject.child = null;
    box.dispose();
  }
}
