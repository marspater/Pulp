#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// A slice of citrus with light behind it. Distances are in radii of the fruit: 0 is its centre, 1 its edge.
// Everything is computed from the position, so there is no texture to load and nothing to keep in memory.
// No fruit was harmed.

// Half the shaders in the world use these numbers, and nobody admits to having chosen them.
static float2 random(float2 p) {
    return fract(sin(float2(dot(p, float2(127.1, 311.7)), dot(p, float2(269.5, 183.3)))) * 43758.5);
}

static float noise(float2 p) {
    float2 cell = floor(p), f = fract(p);
    f = f * f * (3 - 2 * f);
    return mix(mix(random(cell).x, random(cell + float2(1, 0)).x, f.x),
               mix(random(cell + float2(0, 1)).x, random(cell + 1).x, f.x), f.y);
}

static float layeredNoise(float2 p) {
    return 0.5 * noise(p) + 0.3 * noise(p * 2.1 + 7) + 0.2 * noise(p * 4.3 + 3);
}

/// Irregular cells: distance to the middle of the cell, distance to its wall, and a random number per cell.
static float3 cells(float2 p) {
    float2 home = floor(p), f = fract(p), nearest = home;
    float first = 9, second = 9;
    for (int y = -1; y < 2; y++) {
        for (int x = -1; x < 2; x++) {
            float2 neighbour = float2(x, y);
            float d = length(neighbour + 0.15 + 0.7 * random(home + neighbour) - f);
            if (d < first) { second = first; first = d; nearest = home + neighbour; } else { second = min(second, d); }
        }
    }
    return float3(first, second - first, random(nearest + 5).x);
}

/// `front` is how far the light has come that turns the old colours into the new ones.
[[ stitchable ]] half4 citrus(
    float2 position, float4 bounds, float scale, float level, float isDark, float front, float isInward,
    half4 newFlesh, half4 newRind, half4 oldFlesh, half4 oldRind
) {
    float2 p = (position - bounds.xy) / bounds.zw * 2 - 1;
    p.y = -p.y;
    float pixel = 2 / (bounds.z * scale);
    float2 direction = p / max(length(p), 0.001);
    bool dark = isDark > 0.5;
    const float3 pith = float3(1, 0.975, 0.93), white = float3(1, 0.97, 0.86);

    // No fruit is a perfect circle. Without this, it looks like a rubber band with ambitions.
    float edge = length(p) + 0.018 * (noise(direction * 6 + 3) - 0.5) + 0.005 * (noise(direction * 28) - 0.5);
    float2 bent = p + 0.035 * (float2(layeredNoise(p * 4), layeredNoise(p * 4 + 20)) - 0.5);
    float radius = length(bent), turn = fract(atan2(bent.x, bent.y) / (2 * M_PI_F));
    float segment = floor(turn * 10), across = fract(turn * 10);

    // Light on its way from one colour to the next.
    float arrived = smoothstep(-0.05, 0.05, isInward > 0.5 ? edge - front : front - edge);
    float glow = exp(-pow((edge - front) / 0.14, 2));
    float3 flesh = mix(float3(oldFlesh.rgb), float3(newFlesh.rgb), arrived);
    float3 rind = mix(float3(oldRind.rgb), float3(newRind.rgb), arrived);

    // Ten segments with round corners and uneven membranes between them.
    float side = min(across, 1 - across) * 2 * M_PI_F / 10 * radius
        - (0.007 + 0.018 * noise(float2(floor(turn * 10 + 0.5) * 3, radius * 5)));
    float outside = 0.815 - radius, corner = 0.06;
    float inside = side < corner && outside < corner
        ? corner - length(float2(corner - side, corner - outside)) : min(side, outside);

    // Juice cells, stretched along the segment, and how much light each of them lets through.
    float2 stretched = float2((across - 0.5) * 7.5 + segment * 13, radius * 4 + 0.45 * sin(across * 9 + segment * 2));
    float3 cell = cells(stretched + 0.9 * (float2(layeredNoise(p * 7), layeredNoise(p * 7 + 9)) - 0.5));
    float wall = smoothstep(0, 0.2, cell.y);
    float light = (0.6 + 0.28 * (1 - smoothstep(0, 0.75, cell.x)) + 0.3 * (cell.z - 0.5)) * mix(0.62, 1.0, wall);
    light = (light + 0.32 * exp(-radius * radius * 5)) * mix(0.74, 1.0, smoothstep(0, 0.07, inside));
    light += 0.5 * (layeredNoise(p * 2 + 3) - 0.45) + 0.16 * (noise(float2(turn * 110, radius * 3)) - 0.5)
        - 0.06 * smoothstep(0.4, 0.8, radius);

    float shine = light + 0.55 * glow - (dark ? 0 : 0.16);
    float3 lit = mix(rind * (dark ? 0.45 : 0.66), rind, smoothstep(0.1, 0.45, shine));
    lit = mix(lit, flesh, smoothstep(0.42, 0.72, shine));
    lit = mix(lit, mix(flesh, white, 0.8), smoothstep(0.74, 1.12, shine));
    // Without light, the cells are dark in the dark look and pale like pith in the light one.
    float3 unlit = dark
        ? lit * 0.24 + rind * 0.04
        : mix(pith, mix(flesh, rind, 0.25), 0.2 + 0.26 * (1 - clamp(light, 0.0, 1.2)))
            * (0.9 + 0.13 * wall) * mix(0.9, 1.0, smoothstep(0, 0.11, inside));

    // Each segment is worth 10% and fills from the centre outwards.
    float fill = clamp(level * 10 - segment, 0.0, 1.0);
    float isLit = fill > 0.01 ? smoothstep(-pixel * 2, pixel * 2, fill * 0.84 - radius) : 0;
    float3 color = mix(unlit, lit, max(isLit, glow * 0.5));

    float fibre = noise(direction * 24 + edge * 9);
    float3 membrane = dark
        ? mix(rind * 0.34, mix(rind, flesh, 0.5) * 0.72, 0.3 + 0.5 * exp(-edge * edge * 9) + 0.25 * fibre)
        : mix(pith, flesh, 0.2 + 0.12 * fibre);
    color = mix(membrane + flesh * glow * 0.35, color, smoothstep(-pixel, pixel * 2, inside));
    color += mix(flesh, float3(1), 0.5) * exp(-radius * radius * 110) * (dark ? 0.75 : 0.2);

    // Peel: white inside, coloured outside, with pores where there are enough pixels for them.
    float depth = (edge - 0.83) / 0.155;
    float pore = (1 - smoothstep(0.05, 0.45, cells(p * 25).x)) * (1 - smoothstep(0.018, 0.05, pixel));
    float3 inner = dark
        ? mix(rind * 0.34, mix(rind, flesh, 0.5) * 0.72, 0.3 + 0.35 * fibre)
        : mix(pith, flesh, 0.16 + 0.16 * fibre);
    float3 skin = dark
        ? rind * (0.66 + 0.22 * fibre) + flesh * pore * 0.2
        : rind * (0.92 + 0.14 * fibre) + 0.1 * pore;
    float3 peel = mix(inner, skin, smoothstep(0.3, 0.62, depth + 0.3 * (fibre - 0.5)));
    peel *= mix(1.0, 0.74, smoothstep(0.72, 1, depth));
    float reflection = pow(max(dot(direction, float2(-0.707, 0.707)), 0.0), 2.5) * smoothstep(0.62, 0.95, depth);
    peel += mix(flesh, float3(1), 0.55) * reflection * (0.5 + 0.5 * pore) * (dark ? 0.75 : 0.4) + flesh * glow * 0.35;
    color = mix(color, peel, smoothstep(0.825, 0.845, edge));

    color = mix(float3(dot(color, float3(0.3, 0.59, 0.11))), color, 1.12);
    float alpha = 1 - smoothstep(0.985 - 1.5 * pixel, 0.985 + 0.5 * pixel, edge);
    return half4(half3(color * alpha), half(alpha));
}

/// The tint of the pop-up, and the wave that carries the new colour from the fruit across the glass.
/// `front` is measured in radii of the fruit, like in `citrus`, so both move as one.
[[ stitchable ]] half4 ripple(
    float2 position, float4 bounds, float radius, float front, float progress, float spreads,
    float tint, float crest, half4 newFlesh, half4 newRind, half4 oldRind
) {
    float2 p = position - bounds.xy;
    float middle = bounds.w / 2;
    float behind = front * radius - length(p - middle);
    float arrived = spreads > 0.5 ? smoothstep(-6, 6, behind) : progress;
    float3 color = mix(float3(oldRind.rgb), float3(newRind.rgb), arrived);

    // A steep front, a long tail, and nothing left at the end.
    float wave = spreads * smoothstep(-10, 0, behind) * (1 - smoothstep(0, 70, behind)) * (1 - smoothstep(0.6, 1, progress));
    float tip = spreads * exp(-pow(behind / 7, 2)) * (1 - smoothstep(0.6, 1, progress));
    // Like a lens, the glass is brightest at its rim. There is no text there, so only there it may exceed `crest`.
    float depth = middle - length(float2(p.x - clamp(p.x, middle, max(bounds.z - middle, middle)), p.y - middle));
    float rim = 1 - smoothstep(3, 18, depth);
    color = mix(color, mix(float3(newFlesh.rgb), float3(1), 0.6 * tip * rim), wave);
    float alpha = mix(tint, mix(crest, 0.8, rim), wave);
    return half4(half3(color * alpha), half(alpha));
}
