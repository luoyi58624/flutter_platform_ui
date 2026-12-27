import 'package:core_widgets/cores.dart' show EventEngin;
import 'package:core_widgets/event.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

// #region entry
/// 只在独立应用入口安装事件根；网页的预览宿主已有 binding。
void main() {
  EventEngin.ensureInitialized();
  runApp(
    EventEngin.root(
      child: const Directionality(textDirection: .ltr, child: HostExample()),
    ),
  );
}
// #endregion entry

// #region host
/// Widget 负责声明和替换回调，渲染对象负责命中和生命周期。
class InputBox extends SingleChildRenderObjectWidget {
  const InputBox({super.key, required this.event, required super.child});

  final Event event;

  @override
  RenderInputBox createRenderObject(BuildContext context) =>
      RenderInputBox(event);

  @override
  void updateRenderObject(BuildContext context, RenderInputBox renderObject) {
    renderObject.input.event = event;
  }
}

/// 一个接受不透明命中的普通 RenderProxyBox，不依赖 Div。
class RenderInputBox extends RenderProxyBox {
  RenderInputBox(Event event) {
    input = EventEngin(this, event);
  }

  late final EventEngin input;

  @override
  bool hitTestSelf(Offset position) => input.hitTestSelf(position);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    input.attach();
  }

  @override
  void detach() {
    input.detach();
    super.detach();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }
}
// #endregion host

// #region demo
/// 点击坐标以自定义渲染盒的左上角为原点。
class HostExample extends StatefulWidget {
  const HostExample({super.key});

  @override
  State<HostExample> createState() => _HostExampleState();
}

class _HostExampleState extends State<HostExample> {
  String label = '点一下这里';

  @override
  Widget build(BuildContext context) => Center(
    child: InputBox(
      event: Event(
        onTap: (e) => setState(
          () => label = 'x  ${e.localX.round()}    y  ${e.localY.round()}',
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xff134940),
          borderRadius: BorderRadius.circular(16),
        ),
        child: SizedBox(
          width: 240,
          height: 96,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                inherit: false,
                color: Color(0xffb3f7de),
                fontSize: 16,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
// #endregion demo
