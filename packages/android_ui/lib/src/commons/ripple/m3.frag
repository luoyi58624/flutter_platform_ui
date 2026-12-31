#version 460 core
#include <flutter/runtime_effect.glsl>

// Copyright (C) 2021 The Android Open Source Project
// SPDX-License-Identifier: Apache-2.0 (see LICENSE)
// Port of android.graphics.drawable.RippleShader (API 36.1) to runtime-effect
// GLSL. The host clips the mask; the canvas and hotspot use physical pixels.
uniform vec2 uSize;
uniform vec2 uTouch;
uniform vec4 uColor;
uniform float uMaxRadius;
uniform float uProgress;
uniform float uNoisePhase;
uniform vec4 uGrid1;
uniform vec4 uGrid2;
uniform vec4 uGrid3;
out vec4 fragColor;

const float pi = 3.14159265358979323846;
const float effectAlpha = 141.0 / 255.0; // RippleDrawable.DEFAULT_EFFECT_COLOR: 0x8dffffff

float softCircle(vec2 p, vec2 center, float radius, float blur) {
    if (radius <= 0.0) return 0.0;
    float halfBlur = 0.5 * blur;
    return 1.0 - smoothstep(1.0 - halfBlur, 1.0 + halfBlur, distance(p, center) / radius);
}

// AOSP's four moving thresholds sample the same triangular noise field.
float sparkles(vec2 uv) {
    vec2 p = fract(uv * vec2(5.3987, 5.4421));
    p += dot(p.yx, p.xy + vec2(21.5351, 14.3137));
    float xy = p.x * p.y;
    float noise = fract(xy * 95.4307) + fract(xy * 75.04961) - 1.0;
    float sum = 0.0;
    for (int i = 0; i < 4; ++i) {
        float low = float(i) * 0.1;
        float v = noise + sin(pi * (uNoisePhase + 0.35 * float(i)));
        sum += step(low, v) * (1.0 - step(low + 0.05, v));
    }
    return clamp(sum, 0.0, 1.0) * effectAlpha;
}

// Grid.xy is the moving origin, grid.zw is the rotation (cos, sin).
float grid(vec2 uv, vec4 cell, float diameter) {
    mat2 rotation = mat2(cell.z, -cell.w, cell.w, cell.z);
    vec2 p = rotation * (cell.xy - uv) + cell.xy;
    p = mod(p, diameter) / 0.8;
    float halfCell = diameter / 0.8 * 0.5;
    float radius = 0.65 * halfCell;
    return softCircle(p, vec2(halfCell), radius, radius * 50.0);
}

float turbulence(vec2 uv) {
    float a = grid(uv * 0.8, uGrid1, 0.17);
    float b = grid(uv * 0.8, uGrid2, 0.20);
    float c = grid(uv * 0.8, uGrid3, 0.275);
    return clamp(0.45 + 0.8 * ((a * a + b - c) * 0.5), 0.0, 1.0);
}

void main() {
    vec2 p = FlutterFragCoord().xy;
    vec2 center = mix(uTouch, floor(uSize * 0.5), min(2.0 * uProgress, 1.0));
    float radius = uMaxRadius * uProgress;
    float fadeIn = min(uProgress / 0.13, 1.0);
    float fade = min(fadeIn, 1.0 - clamp((uProgress - 0.4) / 0.6, 0.0, 1.0));
    float alpha = softCircle(p, center, radius, 1.0) * fade * uColor.a;
    vec4 wave = vec4(uColor.rgb * alpha, alpha);

    // At 0.5 Android holds just the diffuse circle until the finger lifts.
    if (uProgress >= 0.5) {
        fragColor = wave;
        return;
    }
    float thickness = 0.05 * uMaxRadius;
    float ring = softCircle(p, center, radius + thickness, 1.0)
               - softCircle(p, center, radius - thickness, 1.0);
    vec2 uv = p * (1.0 / uSize);
    vec2 densityUv = uv - mod(uv, 2.1 / uSize);
    float noiseFade = min(fadeIn, 1.0 - clamp((uProgress - 0.4) / 0.1, 0.0, 1.0));
    float sparkle = sparkles(densityUv) * ring * noiseFade * turbulence(uv);
    fragColor = mix(wave, vec4(effectAlpha), sparkle);
}
