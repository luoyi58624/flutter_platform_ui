import 'package:core_widgets/cores.dart'
    show Div, EventEngin, RenderDiv, Semantics, StyleEngin;
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useState;
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/rendering.dart' show PipelineOwner, RenderProxyBox;
import 'package:flutter/widget_previews.dart' show Preview;

/// Tap coordinates.
@Preview(name: 'Tap coordinates', group: 'EventEngin', size: .new(640, 148))
Widget eventHost() => const Div(
  event: .new(behavior: .deferToChild),
  child: HostExample(),
);

// #region entry
/// Install the event root only in a standalone app.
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
/// The widget updates callbacks. The render object handles hits and lifecycle.
class InputBox extends SingleChildRenderObjectWidget {
  const InputBox({super.key, required this.event, required super.child});

  final Event event;

  @override
  RenderInputBox createRenderObject(BuildContext context) => .new(event);

  @override
  void updateRenderObject(BuildContext context, RenderInputBox renderObject) {
    renderObject.input.event = event;
  }
}

/// An opaque RenderProxyBox independent of Div.
class RenderInputBox extends RenderProxyBox {
  RenderInputBox(Event event) {
    input = .new(this, event);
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

/// Paint the label without a Div subtree or another gesture recognizer.
class const BoxLabel(
  final String text, {
  super.key,
  required final Style style,
  final Semantics? semantics,
}) extends LeafRenderObjectWidget {
  @override
  RenderDiv createRenderObject(BuildContext context) => .resolved(
    StyleEngin.resolve(context, style),
    child: text,
    semantics: semantics,
  );

  @override
  void updateRenderObject(BuildContext context, RenderDiv renderObject) {
    renderObject
      ..applyStyle(StyleEngin.resolve(context, style))
      ..semantics = semantics
      ..updateContent(text);
  }
}

// #region demo
/// Use the top left of the custom box as the origin.
class HostExample extends HookWidget {
  const HostExample({super.key});

  @override
  Widget build(BuildContext context) {
    final label = useState('Tap here');

    return Center(
      child: InputBox(
        event: .new(
          onTap: (e) =>
              label.value = 'x  ${e.localX.round()}    y  ${e.localY.round()}',
        ),
        child: PhysicalModel(
          color: const .new(0xff134940),
          borderRadius: .circular(16),
          child: SizedBox(
            width: 240,
            height: 96,
            child: Center(
              child: BoxLabel(
                label.value,
                style: const .new(color: .new(0xffb3f7de), fontSize: 16),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
// #endregion demo
