part of 'core.dart';

const Duration touchLongPressDelay = Duration(milliseconds: 400);

bool isTouchSelectionPointerKind(PointerDeviceKind kind) => switch (kind) {
  .touch || .stylus || .invertedStylus || .unknown => true,
  _ => false,
};

bool isPrimaryPointerDown(PointerDownEvent event) =>
    isTouchSelectionPointerKind(event.kind) || event.buttons & kPrimaryButton != 0;
