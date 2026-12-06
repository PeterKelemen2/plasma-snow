// SPDX-License-Identifier: GPL-2.0-or-later
//
// Background image + procedural snowfall in a single full-screen pass.
//
// Snow model: LAYERS depth layers (index 0 = far, LAYERS-1 = near). Each layer is a
// grid of square cells that scrolls down (fall) and sideways (wind). Each cell holds
// at most one flake. A noise lookup at the (wrapped) cell coordinates decides whether the
// cell is occupied, and gives the flake's position jitter, size, shape, sway and spin.
// Columns belong to one of 4 speed classes, so neighbouring columns fall at slightly
// different speeds.
//
// Cost: this shader runs for every pixel of every frame, and on an iGPU it is bound by
// instruction count and texture latency, not by the number of flakes. So:
//  - grid positions are kept in noise-texture units (1.0 = PERIOD cells), where the
//    noise texel of a cell is simply the position, wrapped with fract();
//  - the lookups of all layers are issued together (they don't depend on each other),
//    instead of one layer after the other;
//  - everything that is the same for all pixels is computed on the CPU.
//
// All time-dependent offsets are accumulated and wrapped on the CPU (double
// precision), so the floats here stay small and the motion never jumps when the
// user changes speed or wind.

#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;

    vec2 uResolution;     // item size in px
    float uTime;          // seconds, wrapped to [0, 64) on the CPU

    // per layer (x = far ... w = near)
    vec4 uCell;           // cell size in px
    vec4 uScale;          // 1 / (cell * PERIOD): px -> noise-texture units
    vec4 uFlake;          // base flake size in px
    vec4 uOccupancy;      // probability that a cell holds a flake (0..1)
    vec4 uAlpha;          // layer opacity
    vec4 uWind;           // horizontal offset in texture units, wrapped to [0, 1)
    vec4 uFall;           // vertical offset of a speed-1.0 column in texture units,
                          // wrapped to [0, SPEED_PERIOD)

    float uSizeVar;       // 0..1
    float uSwayPx;        // sway amplitude in px at near depth (scaled by layer)
    float uSpin;          // 0 = off, 1 = on
    float uShapeMask;     // bit mask of enabled shapes (1..7)
    vec4 uTint;           // premultiplied flake color

    // background
    vec4 uBgColor;
    vec4 uImgRect;        // image placement in px: x, y, w, h
    float uHasImage;      // 0 / 1
    float uTile;          // 0 / 1
};

layout(binding = 1) uniform sampler2D flake0;
layout(binding = 2) uniform sampler2D flake1;
layout(binding = 3) uniform sampler2D flake2;
layout(binding = 4) uniform sampler2D bgImage;
layout(binding = 5) uniform sampler2D noiseTex;

const int LAYERS = 4;
const float PERIOD = 256.0;   // rows/columns before the noise pattern repeats = noise texture size
const float TAU = 6.2831853;
const float BASE_FREQ = TAU / 64.0;  // uTime wraps every 64 s; all sway/spin frequencies are multiples of this

// Random numbers come from a 256x256 RGB noise texture (images/noise.png), sampled
// with nearest filtering at a position in texture units (one texel per cell).
// Neighbouring pixels read the same texel, so this is almost free, and much cheaper
// than ALU hashes on iGPUs (Phase 0 measurement). The caller wraps p to [0, 1).
vec3 rnd(vec2 p)
{
    return textureLod(noiseTex, p, 0.0).rgb;
}

float pick(vec4 v, int i)
{
    return i == 0 ? v.x : (i == 1 ? v.y : (i == 2 ? v.z : v.w));
}

vec4 sampleShape(int shape, vec2 uv, float lod)
{
    if (shape == 0) return textureLod(flake0, uv, lod);
    if (shape == 1) return textureLod(flake1, uv, lod);
    return textureLod(flake2, uv, lod);
}

// Map a random value to one of the enabled shapes in uShapeMask.
int chooseShape(float r)
{
    int mask = int(uShapeMask);
    int count = (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1);
    int n = int(r * float(max(count, 1)));
    for (int s = 0; s < 3; ++s) {
        if (((mask >> s) & 1) == 1) {
            if (n == 0) return s;
            --n;
        }
    }
    return 0;
}

vec3 background(vec2 px)
{
    vec3 col = uBgColor.rgb;
    if (uHasImage > 0.5) {
        vec2 uv = (px - uImgRect.xy) / uImgRect.zw;
        if (uTile > 0.5)
            uv = fract(uv);
        if (all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)))) {
            vec4 img = texture(bgImage, uv);          // premultiplied
            col = img.rgb + col * (1.0 - img.a);
        }
    }
    return col;
}

// Draws the flake of an occupied cell over col. c = the cell's noise position
// (texture units, wrapped), cellPos = the pixel's position in the grid (texture
// units), h = the cell's first noise texel.
vec3 drawFlake(vec3 col, int i, vec2 c, vec2 cellPos, vec3 h)
{
    float cell  = pick(uCell, i);
    float flake = pick(uFlake, i);
    vec3 h2 = rnd(fract(c + vec2(128.0, 101.0) / PERIOD));  // jitter y, sway freq, sway phase
    vec3 h3 = rnd(fract(c + vec2(64.0, 37.0) / PERIOD));    // angle, spin, shape

    float size  = flake * (1.0 + uSizeVar * (h.y * 2.0 - 1.0) * 0.5);
    float swayA = uSwayPx * (flake / uFlake.w);
    float slack = max(cell - size - 2.0 * swayA, 0.0);

    vec2 local = (fract(cellPos * PERIOD) - 0.5) * cell;
    local -= (vec2(h.z, h2.x) - 0.5) * slack;
    local.x -= swayA * sin(uTime * BASE_FREQ * floor(mix(6.0, 15.0, h2.y)) + h2.z * TAU);

    float ang = h3.x * TAU + uSpin * uTime * BASE_FREQ * floor(mix(-6.0, 7.0, h3.y));
    float c_ = cos(ang), s = sin(ang);
    vec2 uv = mat2(c_, s, -s, c_) * local / size + 0.5;

    if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0))))
        return col;

    int shape = chooseShape(h3.z);
    float texPx = float(textureSize(flake0, 0).x);
    float lod = max(log2(texPx / size), 0.0);
    vec4 f = sampleShape(shape, uv, lod) * uTint * pick(uAlpha, i);
    return f.rgb + col * (1.0 - f.a);
}

void main()
{
    vec2 px = qt_TexCoord0 * uResolution;
    vec3 col = background(px);
    if (uOccupancy.w <= 0.0) {          // no snow (the near layer has the largest cells)
        fragColor = vec4(col, 1.0) * qt_Opacity;
        return;
    }

    // Stage 1: the column of every layer, and its random value (from a texel row of
    // its own per layer). The four lookups are independent, so they run together.
    vec4 u = fract(px.x * uScale - uWind);
    const vec4 colRow = (vec4(255.0, 242.0, 229.0, 216.0) + 0.5) / PERIOD;
    vec4 colRnd = vec4(rnd(vec2(u.x, colRow.x)).b, rnd(vec2(u.y, colRow.y)).b,
                       rnd(vec2(u.z, colRow.z)).b, rnd(vec2(u.w, colRow.w)).b);

    // Stage 2: the row. Each column has a random phase (colRnd) and falls at one of
    // 4 speeds, 0.85 ... 1.15 = 17/20 ... 23/20. uFall is wrapped to 20 (texture
    // units), so uFall * speed only jumps by whole multiples of 1 when it wraps.
    vec4 speed = 0.85 + 0.1 * floor(colRnd * 4.0);
    vec4 v = fract(px.y * uScale + colRnd - uFall * speed);

    // The cell lookups, at a different texel column per layer (61 apart).
    vec4 uc = fract(u + vec4(0.0, 61.0, 122.0, 183.0) / PERIOD);
    vec3 h0 = rnd(vec2(uc.x, v.x));
    vec3 h1 = rnd(vec2(uc.y, v.y));
    vec3 h2 = rnd(vec2(uc.z, v.z));
    vec3 h3 = rnd(vec2(uc.w, v.w));

    // Stage 3: only occupied cells draw a flake (far to near).
    bvec4 hit = lessThan(vec4(h0.x, h1.x, h2.x, h3.x), uOccupancy);
    if (any(hit)) {
        if (hit.x) col = drawFlake(col, 0, vec2(uc.x, v.x), vec2(u.x, v.x), h0);
        if (hit.y) col = drawFlake(col, 1, vec2(uc.y, v.y), vec2(u.y, v.y), h1);
        if (hit.z) col = drawFlake(col, 2, vec2(uc.z, v.z), vec2(u.z, v.z), h2);
        if (hit.w) col = drawFlake(col, 3, vec2(uc.w, v.w), vec2(u.w, v.w), h3);
    }

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
