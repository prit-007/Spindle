#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uBpm;
uniform vec4 uColor0;
uniform vec4 uColor1;
uniform vec4 uColor2;
uniform vec4 uColor3;

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  float t = uTime * 6.2831853;
  float beatMod = uBpm > 0.0
      ? 1.0 + 0.04 * sin(uTime * 24.0 * (clamp(uBpm, 50.0, 180.0) / 60.0) * 6.2831853)
      : 1.0;

  // Organic slow drift across 4 corner anchors (seamless 0..1 uTime loop).
  vec2 warp = vec2(
    sin(uv.y * 3.14159 + t) * 0.08 + cos(uv.x * 2.1 - t) * 0.05,
    cos(uv.x * 3.14159 - t) * 0.08 + sin(uv.y * 2.3 + t) * 0.05
  ) * beatMod;
  vec2 p = clamp(uv + warp, vec2(0.0), vec2(1.0));

  vec4 top = mix(uColor0, uColor1, smoothstep(0.0, 1.0, p.x));
  vec4 bottom = mix(uColor2, uColor3, smoothstep(0.0, 1.0, p.x));
  fragColor = mix(top, bottom, smoothstep(0.0, 1.0, p.y));
}
