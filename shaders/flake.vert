// SPDX-License-Identifier: GPL-2.0-or-later
//
// Snowflakes as real geometry: one quad per flake, placed,
// rotated and squashed here, so the fragment shader only runs on the pixels a flake
// covers. (The full-screen procedural version ran the snow code for every pixel,
// though only a few percent of them show a flake.)
//
// The mesh is a GridMesh strip of 4 * N - 1 columns and 1 row, N = LAYERS * uCount
// flakes: first the far layer's, last the near layer's, so they are drawn far to
// near (one draw call for all layers keeps the CPU cost per frame down). GridMesh cells share
// their vertices, so the quads are made independent like this: flake k owns vertex
// columns 4k .. 4k+3. Columns 4k+1 and 4k+2 are the quad's left and right edge;
// column 4k sits on the quad's top-left corner and column 4k+3 on its top-right
// corner (both of its vertices). Every other cell then has two equal corners in
// each of its triangles, so it has no area and draws nothing.
//
// Motion, from large to small scale (the same model as before):
//  - fall and wind: accumulated and wrapped on the CPU per layer, in units of the
//    wrap span (the screen plus a margin on each side), so the floats stay small;
//  - speed classes: each flake falls at one of 11 speeds, 15/20 ... 25/20;
//  - air flow: a smooth displacement field (two coupled sine waves), shared by all
//    layers and scaled by depth;
//  - flutter: a pendulum arc (falling-leaf motion), with a tilt that follows it;
//  - spin and tumble (turning about an axis in the screen plane).
//
// Every time a flake leaves the bottom of the span and comes back at the top, it
// gets new random values (column, size, shape, ...), so the pattern does not repeat
// every few seconds.

#version 440

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;

layout(location = 0) out vec2 vUv;      // atlas coordinates
layout(location = 1) out float vAlpha;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    // per layer (x = far ... w = near)
    vec4 uFlake;          // base flake size in px
    vec4 uSwayA;          // flutter amplitude in px
    vec4 uAlpha;          // layer opacity
    vec4 uWind;           // horizontal offset in spans, wrapped to [0, 1)
    vec4 uFall;           // vertical offset of a speed-1.0 flake in spans, wrapped to [0, 20)
    vec4 uFlowAmp;        // air-flow displacement amplitude in px

    // all layers
    float uCols;          // mesh columns = 4 * LAYERS * uCount - 1
    float uCount;         // flakes per layer
    vec2 uSpan;           // wrap span in px: size + 2 * margin
    float uMargin;        // px outside the item on each side
    float uTime;          // s, wrapped to [0, 64) on the CPU
    vec2 uFlowPh;         // air-flow wave phases (rad, wrapped on the CPU)
    float uSizeVar;       // 0..1
    float uSpin;          // 0 = off, 1 = on
    vec4 uShapes;         // enabled shapes: count, then their atlas tiles (0..2)
    vec4 uTint;           // premultiplied flake color
};

out gl_PerVertex { vec4 gl_Position; };

const float TAU = 6.2831853;
const float BASE_FREQ = TAU / 64.0;  // uTime wraps every 64 s; all frequencies are multiples of this
const float PHI = 0.61803399;        // golden ratio: flake k's column, evenly spread for any count

float pick(vec4 v, int i)
{
    return i == 0 ? v.x : (i == 1 ? v.y : (i == 2 ? v.z : v.w));
}

uint pcg(uint v)
{
    uint s = v * 747796405u + 2891336453u;
    uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
    return (w >> 22u) ^ w;
}

float rnd(inout uint seed)
{
    seed = pcg(seed);
    return float(seed >> 8) * (1.0 / 16777216.0);
}

void main()
{
    // Which flake, and which corner of its quad.
    int col = int(qt_MultiTexCoord0.x * uCols + 0.5);
    int f = col >> 2;
    int part = col & 3;
    int count = int(uCount);
    int layer = f / count;
    int k = f - layer * count;      // flake number within its layer
    vec2 corner = vec2(part < 2 ? -0.5 : 0.5,
                       (part == 1 || part == 2) ? qt_MultiTexCoord0.y - 0.5 : -0.5);

    // Values fixed for the flake's lifetime: speed class and vertical phase.
    float flake = pick(uFlake, layer), swayA = pick(uSwayA, layer);
    uint seed = pcg(uint(k) * 4u + uint(layer));
    float n = 15.0 + floor(rnd(seed) * 11.0);           // speed = n / 20
    float y = rnd(seed) + pick(uFall, layer) * (n / 20.0);
    // The pass number changes by n when uFall wraps (20 * n / 20), so mod(pass, n)
    // only changes when the flake wraps from the bottom to the top of the span.
    float pass = mod(floor(y), n);
    y = fract(y);

    // Values for this pass.
    seed = pcg(seed ^ (uint(pass) * 2654435761u));
    float x = fract(float(k) * PHI + 0.3 * rnd(seed) + pick(uWind, layer));
    float size = flake * (1.0 + uSizeVar * (rnd(seed) - 0.5));
    float rSway = rnd(seed), rPhase = rnd(seed);
    float rAngle = rnd(seed), rSpin = rnd(seed), rShape = rnd(seed);

    vec2 pos = vec2(x, y) * uSpan - uMargin;

    // Air flow.
    float s2 = sin(dot(pos, vec2(0.0029, -0.0023)) + uFlowPh.y);
    float s1 = sin(dot(pos, vec2(0.0011, 0.0031)) + uFlowPh.x + 0.9 * s2);
    pos += pick(uFlowAmp, layer) * vec2(s1, 0.7 * s2);

    // Flutter: sideways swing with a little 3rd harmonic, rising at the ends of
    // the swing: cos(2θ) = 1 - 2 sin²θ.
    float th = uTime * BASE_FREQ * floor(mix(10.0, 28.0, rSway)) + rPhase * TAU;
    float sth = sin(th), cth = cos(th);
    float s3 = sth * (3.0 - 4.0 * sth * sth);                    // sin(3θ)
    pos.x += swayA * (0.85 * sth + 0.15 * s3);
    pos.y += swayA * 0.3 * (1.0 - 2.0 * sth * sth);

    // Spin, plus a tilt that follows the swing (the flake leans into its motion).
    float ang = rAngle * TAU + uSpin * uTime * BASE_FREQ * floor(mix(-6.0, 7.0, rSpin))
              + 0.35 * cth * min(swayA / max(size, 1.0), 1.0);
    // Tumble: turning about the flake's own x axis makes it look narrower in y.
    float tumble = cos(uTime * BASE_FREQ * floor(mix(3.0, 11.0, fract(rAngle * 17.0))) + rSpin * TAU);
    float squash = mix(1.0, 0.45 + 0.55 * abs(tumble), uSpin);

    vec2 q = corner * vec2(size, size * squash);
    float cs = cos(ang), sn = sin(ang);
    pos += vec2(cs * q.x + sn * q.y, -sn * q.x + cs * q.y);

    // One of the enabled shapes; each is a tile of the atlas.
    float t = floor(rShape * uShapes.x);
    float tile = t < 0.5 ? uShapes.y : (t < 1.5 ? uShapes.z : uShapes.w);
    vUv = vec2((corner.x + 0.5 + tile) * 0.25, corner.y + 0.5);
    vAlpha = pick(uAlpha, layer) * qt_Opacity;

    gl_Position = qt_Matrix * vec4(pos, 0.0, 1.0);
}
