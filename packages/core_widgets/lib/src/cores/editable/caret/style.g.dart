// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'style.dart';

// **************************************************************************
// _ModelGenerator
// **************************************************************************

mixin _$CaretStyle implements ElMergeModel<CaretStyle> {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! CaretStyle || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as CaretStyle;
    return $self.visible == other.visible &&
        $self.color == other.color &&
        $self.width == other.width &&
        $self.height == other.height &&
        $self.radius == other.radius &&
        $self.offset == other.offset &&
        $self.showInSelection == other.showInSelection &&
        $self.blink == other.blink &&
        $self.motionDuration == other.motionDuration &&
        $self.motionCurve == other.motionCurve;
  }

  @override
  int get hashCode {
    final $self = this as CaretStyle;
    return Object.hash(
      runtimeType,
      $self.visible.hashCode,
      $self.color.hashCode,
      $self.width.hashCode,
      $self.height.hashCode,
      $self.radius.hashCode,
      $self.offset.hashCode,
      $self.showInSelection.hashCode,
      $self.blink.hashCode,
      $self.motionDuration.hashCode,
      $self.motionCurve.hashCode,
    );
  }

  CaretStyle copyWith({
    bool? visible,
    Color? color,
    double? width,
    double? height,
    double? radius,
    Offset? offset,
    bool? showInSelection,
    CaretBlink? blink,
    Duration? motionDuration,
    Curve? motionCurve,
  }) {
    final $self = this as CaretStyle;
    return CaretStyle(
      visible: visible ?? $self.visible,
      color: color ?? $self.color,
      width: width ?? $self.width,
      height: height ?? $self.height,
      radius: radius ?? $self.radius,
      offset: offset ?? $self.offset,
      showInSelection: showInSelection ?? $self.showInSelection,
      blink: blink ?? $self.blink,
      motionDuration: motionDuration ?? $self.motionDuration,
      motionCurve: motionCurve ?? $self.motionCurve,
    );
  }

  @override
  CaretStyle merge(CaretStyle? other) {
    final $self = this as CaretStyle;
    if (other == null) return $self;
    final $blink = other.blink;

    return CaretStyle(
      visible: other.visible ?? $self.visible,
      color: other.color ?? $self.color,
      width: other.width ?? $self.width,
      height: other.height ?? $self.height,
      radius: other.radius ?? $self.radius,
      offset: other.offset ?? $self.offset,
      showInSelection: other.showInSelection ?? $self.showInSelection,
      blink: $self.blink == null ? $blink : ($blink == null ? $self.blink : $self.blink!.merge($blink)),
      motionDuration: other.motionDuration ?? $self.motionDuration,
      motionCurve: other.motionCurve ?? $self.motionCurve,
    );
  }
}

mixin _$CaretBlink implements ElMergeModel<CaretBlink> {
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! CaretBlink || runtimeType != other.runtimeType) {
      return false;
    }
    final $self = this as CaretBlink;
    return $self.enabled == other.enabled &&
        $self.onDuration == other.onDuration &&
        $self.offDuration == other.offDuration &&
        $self.resumeDelay == other.resumeDelay &&
        $self.fadeDuration == other.fadeDuration &&
        $self.fadeCurve == other.fadeCurve;
  }

  @override
  int get hashCode {
    final $self = this as CaretBlink;
    return Object.hash(
      runtimeType,
      $self.enabled.hashCode,
      $self.onDuration.hashCode,
      $self.offDuration.hashCode,
      $self.resumeDelay.hashCode,
      $self.fadeDuration.hashCode,
      $self.fadeCurve.hashCode,
    );
  }

  CaretBlink copyWith({
    bool? enabled,
    Duration? onDuration,
    Duration? offDuration,
    Duration? resumeDelay,
    Duration? fadeDuration,
    Curve? fadeCurve,
  }) {
    final $self = this as CaretBlink;
    return CaretBlink(
      enabled: enabled ?? $self.enabled,
      onDuration: onDuration ?? $self.onDuration,
      offDuration: offDuration ?? $self.offDuration,
      resumeDelay: resumeDelay ?? $self.resumeDelay,
      fadeDuration: fadeDuration ?? $self.fadeDuration,
      fadeCurve: fadeCurve ?? $self.fadeCurve,
    );
  }

  @override
  CaretBlink merge(CaretBlink? other) {
    final $self = this as CaretBlink;
    if (other == null) return $self;

    return CaretBlink(
      enabled: other.enabled ?? $self.enabled,
      onDuration: other.onDuration ?? $self.onDuration,
      offDuration: other.offDuration ?? $self.offDuration,
      resumeDelay: other.resumeDelay ?? $self.resumeDelay,
      fadeDuration: other.fadeDuration ?? $self.fadeDuration,
      fadeCurve: other.fadeCurve ?? $self.fadeCurve,
    );
  }
}
