#version 460 core
#include <flutter/runtime_effect.glsl>

// ImageFilter supplies the clipped backdrop and its physical dimensions.
uniform vec2 uSize;
uniform sampler2D uBackdrop;
out vec4 fragColor;

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 halfSize = 0.5 * uSize;
  float radius = min(halfSize.x, halfSize.y);

  // Distance and surface normal relative to the capsule's center segment.
  vec2 local = p - halfSize;
  vec2 axis = halfSize - vec2(radius);
  vec2 outward = local - clamp(local, -axis, axis);
  float distanceToAxis = length(outward);
  vec2 normal = outward / max(distanceToAxis, 0.001);
  float depth = radius - distanceToAxis;

  // The flat center transmits the image. Only the rounded lip bends it.
  float lip = 1.0 - smoothstep(0.0, 0.48 * radius, depth);
  vec2 uv = (p - normal * (radius * 0.38 * lip * lip)) / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  vec4 sampleColor = texture(uBackdrop, uv);
  // Concentrate light at opposing arcs, not in a uniform white outline.
  float incidence = dot(normal, vec2(-0.6, -0.8));
  float glint = pow(abs(incidence), 5.0) * lip;
  fragColor = vec4(mix(sampleColor.rgb, vec3(sampleColor.a), glint * 0.34), sampleColor.a);
}
