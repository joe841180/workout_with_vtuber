// liquid_glass.frag
// LiquidLens — Flutter fragment shader for GENUINE Liquid Glass refraction.
// Copyright (c) 2026 Ashutosh Sharma (DevBehindYou), MIT License.
// Source: https://github.com/DevBehindYou/LiquidLens @ 0dc4b52
// Full licence text: lib/third_party/liquid_lens/LICENSE
// ---------------------------------------------------------------------------
// Same optical model as upstream (and the web engine):
//   • rounded-rectangle signed distance field (SDF)
//   • convex-squircle edge profile  h(x) = (1 - (1-x)^4)^(1/4)
//   • Snell refraction (air n=1 → glass n=1.5) giving a per-depth deflection
//   • displacement along the OUTWARD normal → a magnifying rim
//
// LOCAL PATCHES (upstream does not refract correctly as shipped):
//   1. uSize is overwritten by the engine with the size of the bound backdrop
//      texture (the whole screen), NOT the element. The element's own rect now
//      arrives separately in uRect, and everything is in physical pixels.
//   2. The backdrop texture is upside-down on Impeller's OpenGL ES backend.
//   3. The profile's maximum is a constant, so it is no longer searched for with
//      a 17-step loop on every edge pixel.
//   4. smoothstep() with edge0 > edge1 is undefined in GLSL; rewritten.
//   5. The filter covers a rect larger than the pane (so the rim has pixels to
//      sample), and the rounded shape is masked here.

#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2  uSize;     // backdrop texture size (px) — set by the engine
uniform vec4  uRect;     // element rect on screen: left, top, width, height (px)
uniform float uRadius;   // corner radius (px)
uniform float uBezel;    // refracting edge band width (px)
uniform float uScale;    // max displacement (px)  == "refraction"
uniform sampler2D uBackdrop; // the (blurred) content behind the glass

out vec4 fragColor;

const float N = 1.0 / 1.5;             // air → glass
const float PROFILE_MAX = 1.1004;      // profile(0), the curve's maximum

// Signed distance to a rounded rectangle centred on the origin. <0 inside.
float sdRoundRect(vec2 p, vec2 halfSize, float r) {
    vec2 q = abs(p) - halfSize + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Convex squircle height across the bezel, x in [0,1] (outer → inner).
float squircle(float x) {
    x = clamp(x, 0.0, 1.0);
    return pow(1.0 - pow(1.0 - x, 4.0), 0.25);
}

// Refraction deflection magnitude at normalized depth t (Snell on the slope).
float profile(float t) {
    float e = 0.001;
    float slope = (squircle(t + e) - squircle(t - e)) / (2.0 * e);
    float th1 = atan(slope);
    float th2 = asin(clamp(N * sin(th1), -1.0, 1.0));
    return tan(th1 - th2);
}

void main() {
    vec2 fragCoord = FlutterFragCoord().xy;
    vec2 halfSize = uRect.zw * 0.5;
    vec2 p = fragCoord - uRect.xy - halfSize;

    float dist  = sdRoundRect(p, halfSize, uRadius);  // <0 inside
    float depth = -dist;

    vec2 disp = vec2(0.0);

    if (dist < 0.0 && depth < uBezel) {
        float mag = min(profile(depth / uBezel) / PROFILE_MAX, 1.0);

        // outward normal = gradient of the SDF (finite differences)
        float e = 1.0;
        float gx = sdRoundRect(p + vec2(e, 0.0), halfSize, uRadius)
                 - sdRoundRect(p - vec2(e, 0.0), halfSize, uRadius);
        float gy = sdRoundRect(p + vec2(0.0, e), halfSize, uRadius)
                 - sdRoundRect(p - vec2(0.0, e), halfSize, uRadius);
        vec2 n = normalize(vec2(gx, gy) + 1e-6);

        disp = n * mag * uScale;      // push outward → magnifying lens
    }

    // sample the backdrop shifted by the displacement (in uv space)
    vec2 sampleUV = clamp((fragCoord + disp) / uSize, 0.0, 1.0);
#ifdef IMPELLER_TARGET_OPENGLES
    sampleUV.y = 1.0 - sampleUV.y;
#endif
    vec4 col = texture(uBackdrop, sampleUV);

    // a faint specular rim right at the edge for extra "glass"
    float rim = (1.0 - smoothstep(0.0, uBezel, depth)) * step(0.0, depth);
    col.rgb += rim * 0.12 * col.a;

    // premultiplied, so this fades to transparent outside the pane (1px AA)
    fragColor = col * clamp(0.5 - dist, 0.0, 1.0);
}
