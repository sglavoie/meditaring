#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The texture of sanded end grain, laid over the slice the tree's Canvas draws: fine fibre running
// round the rings, the faint pale flecks of rays running out from the pith, a scatter of pores,
// and the long shallow arcs a saw leaves. Only the shading changes; every colour the Canvas chose
// (a ring's wood, its season, a highlight, the gold of a ring growing) stays what it was.
//
// Everything is worked out in the slice's own units, `unit` of them from the pith to the bark,
// so the texture belongs to the wood: it zooms and moves with it, and looks the same on a widget,
// the home screen or a print.

namespace grain {

float hash(float3 p) {
    p = fract(p * float3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yxz + 33.33);
    return fract((p.x + p.y) * p.z);
}

// Smooth value noise, 0...1.
float noise(float3 p) {
    float3 i = floor(p);
    float3 f = fract(p);
    float3 u = f * f * (3.0 - 2.0 * f);
    float n000 = hash(i);
    float n100 = hash(i + float3(1, 0, 0));
    float n010 = hash(i + float3(0, 1, 0));
    float n110 = hash(i + float3(1, 1, 0));
    float n001 = hash(i + float3(0, 0, 1));
    float n101 = hash(i + float3(1, 0, 1));
    float n011 = hash(i + float3(0, 1, 1));
    float n111 = hash(i + float3(1, 1, 1));
    return mix(mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y),
               mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y), u.z);
}

// Two octaves, so the grain still has detail when it's zoomed in on.
float fbm(float3 p) {
    return 0.65 * noise(p) + 0.35 * noise(p * 2.03 + 17.0);
}

}

/// `center`: the pith, in the view's points. `radius`: the slice's radius in points, as drawn
/// (zoom included). `seed`: a phase of the tree's own, so two trees don't share one plank.
/// `amount`: how strongly the texture shows, 0...1.
[[ stitchable ]] half4 woodGrain(float2 position, half4 color, float2 center, float radius, float seed, float amount) {
    if (color.a < 0.01 || radius < 1.0) { return color; }
    // The slice's own units: 150 from the pith to the bark.
    const float unit = 150.0;
    float2 q = (position - center) / radius * unit;
    float r = length(q);
    float2 dir = r > 0.001 ? q / r : float2(0.0, 1.0);
    float3 s = float3(seed, seed * 1.7, seed * 0.3);

    // Fibre: streaks drawn out along the rings, fine across them and long around them. Sampling
    // round a circle in the noise keeps them seamless all the way round.
    float fibre = grain::fbm(float3(r * 1.35, q.x * 0.07, q.y * 0.07) + s) - 0.5;

    // Rays: thin pale flecks running out from the pith, sparse, each a short run along its spoke.
    float ray = grain::noise(float3(dir * 210.0, r * 0.045) + s.zyx);
    ray = smoothstep(0.80, 0.93, ray) * smoothstep(4.0, 14.0, r);

    // Finer growth within the rings: faint lines a little closer than the fibre's streaks.
    float fine = grain::noise(float3(r * 3.1, q.x * 0.11, q.y * 0.11) + s.yzx) - 0.5;

    // Figure: broad, soft patches a shade lighter or darker, as no slice is even all over.
    float figure = grain::fbm(float3(q * 0.022, seed * 0.1)) - 0.5;

    // Pores: a fine scatter of tiny dark specks, longer round the ring than across it.
    float pore = step(0.972, grain::hash(floor(float3(r * 1.2, atan2(q.y, q.x) * r * 0.45, 3.0)) + s));

    // Saw marks: long shallow arcs from a blade far off to one side, uneven in depth.
    float2 blade = float2(-unit * 3.2, -unit * 1.1);
    float saw = sin(length(q - blade) * 0.95 + grain::noise(float3(q * 0.02, 5.0)) * 3.0);
    saw *= grain::noise(float3(q * 0.012, 9.0 + seed));

    float shade = 1.0 + amount * (0.17 * fibre + 0.08 * fine + 0.10 * figure - 0.10 * pore + 0.035 * saw);
    half3 rgb = color.rgb * half(shade);
    // Rays catch a little light, towards the paler wood they are.
    rgb = mix(rgb, color.rgb * half(1.10) + half(0.025) * color.a, half(ray * 0.7 * amount));
    return half4(min(rgb, half3(color.a)), color.a);
}
