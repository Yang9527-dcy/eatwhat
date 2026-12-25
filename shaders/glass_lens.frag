#version 460 core
// 日尝 · Daily Taste — live backdrop glass lens (Impeller / ImageFilter.shader).
//
// This is a new implementation written for 日尝. Each glass widget hands the
// engine its actual backdrop; this shader bends that live backdrop with a
// rounded-box SDF, a bevelled normal, Snell refraction, optional RGB dispersion
// and a variable-radius frosted blur. The warm rim light is painted natively
// on top so type and icons always stay crisp.

precision highp float;

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;        // floats 0..1 — bound automatically by the engine
uniform vec4 uOptics;      // 2..5  radius, thickness, ior, dispersion
uniform vec4 uShape;       // 6..9  intensity, magnification, blur sigma, saturation
uniform vec4 uTint;        // 10..13 rgb, alpha
uniform sampler2D uBackdrop;

out vec4 fragColor;

float sdRound(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec2 safeUv(vec2 pixel) {
    vec2 uv = pixel / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
    uv.y = 1.0 - uv.y;
#endif
    return clamp(uv, vec2(0.0008), vec2(0.9992));
}

vec3 backdropAt(vec2 pixel) {
    return texture(uBackdrop, safeUv(pixel)).rgb;
}

// A compact rotated 5-tap frosted sample. Five bilinear reads are enough to
// melt edges into haze while keeping the glass cheap enough for 120 Hz.
vec3 frostedAt(vec2 pixel, float sigma) {
    if (sigma < 0.15) return backdropAt(pixel);
    vec3 acc = backdropAt(pixel) * 0.36;
    float s = sigma;
    acc += backdropAt(pixel + vec2( s * 0.86,  s * 0.32)) * 0.16;
    acc += backdropAt(pixel + vec2(-s * 0.42,  s * 0.92)) * 0.16;
    acc += backdropAt(pixel + vec2(-s * 0.96, -s * 0.30)) * 0.16;
    acc += backdropAt(pixel + vec2( s * 0.34, -s * 0.94)) * 0.16;
    return acc;
}

void main() {
    vec2 p = FlutterFragCoord().xy;
    vec2 halfSize = uSize * 0.5;
    vec2 q = p - halfSize;
    float radius = uOptics.x;
    float thickness = max(1.0, uOptics.y);
    float ior = max(1.02, uOptics.z);
    float dispersion = uOptics.w;
    float intensity = uShape.x;
    float magnification = max(0.5, uShape.y);
    float blurSigma = uShape.z;
    float saturation = uShape.w;

    float sd = sdRound(q, halfSize, radius);
    float sdInside = min(sd, 0.0);

    // SDF gradient -> bevel normal. The lens is flush at the centre and bends
    // the backdrop progressively more as it approaches the rounded rim.
    vec2 grad = vec2(
        sdRound(q + vec2(1.0, 0.0), halfSize, radius) - sd,
        sdRound(q + vec2(0.0, 1.0), halfSize, radius) - sd
    );
    float nCos = clamp((thickness + sdInside) / thickness, 0.0, 1.0);
    float nSin = sqrt(max(0.0, 1.0 - nCos * nCos));
    vec3 normal = normalize(vec3(grad * nCos, max(nSin, 0.001)));

    // Optic path thickness inside a rounded bevelled slab.
    float h = sdInside < -thickness
        ? thickness
        : sqrt(max(0.0, sdInside * (-2.0 * thickness - sdInside)));
    float pathLength = h + 8.0 * thickness;
    vec2 base = halfSize + q / magnification;
    vec3 incoming = vec3(0.0, 0.0, -1.0);
    vec3 rayG = refract(incoming, normal, 1.0 / ior);
    float travel = pathLength * intensity / max(0.10, -rayG.z);

    vec3 sampled;
    if (dispersion > 0.0001) {
        vec3 rayR = refract(incoming, normal, 1.0 / max(1.01, ior - dispersion));
        vec3 rayB = refract(incoming, normal, 1.0 / (ior + dispersion));
        vec2 pxR = base + rayR.xy * pathLength * intensity / max(0.10, -rayR.z);
        vec2 pxG = base + rayG.xy * travel;
        vec2 pxB = base + rayB.xy * pathLength * intensity / max(0.10, -rayB.z);
        // Clear controls use crisp per-channel reads (3 taps total). Frosted
        // lenses pay for the blur once per channel only when needed.
        if (blurSigma < 3.2) {
            sampled = vec3(backdropAt(pxR).r, backdropAt(pxG).g, backdropAt(pxB).b);
        } else {
            sampled = vec3(
                frostedAt(pxR, blurSigma).r,
                frostedAt(pxG, blurSigma).g,
                frostedAt(pxB, blurSigma).b
            );
        }
    } else {
        sampled = frostedAt(base + rayG.xy * travel, blurSigma);
    }

    // A restrained saturation lift keeps the backdrop lively through the tint.
    float luma = dot(sampled, vec3(0.2126, 0.7152, 0.0722));
    sampled = mix(vec3(luma), sampled, saturation);
    sampled = mix(sampled, uTint.rgb, clamp(uTint.a, 0.0, 1.0));

    // A tiny ordered dither prevents banding across big soft frosted cards.
    float n = fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
    sampled += (n - 0.5) * (1.1 / 255.0);
    fragColor = vec4(clamp(sampled, 0.0, 1.0), 1.0);
}
