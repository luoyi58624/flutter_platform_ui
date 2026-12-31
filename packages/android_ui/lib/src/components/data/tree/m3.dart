part of 'index.dart';

extension on StyleContext {
  Style _m3Selected() =>
      Style(
        color: onSecondaryContainer,
        iconColor: onSecondaryContainer,
        fontWeight: .w500,
        bgColor: secondaryContainer,
      ).merge(
        AndroidRippleExt.feedback(
          onSecondaryContainer,
          hoverOpacity: .08,
          pressOpacity: .10,
          background: secondaryContainer,
        ),
      );
}
