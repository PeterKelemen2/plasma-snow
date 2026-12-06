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
    vec4 uFlake;          // base flake size in px
    vec4 uOccupancy;      // probability that a cell holds a flake (0..1)
    vec4 uAlpha;          // layer opacity
    vec4 uWindOff;        // horizontal offset in px, wrapped to uCell * PERIOD
    vec4 uFallOff0;       // vertical offset of each speed class, for layer 0
    vec4 uFallOff1;
    vec4 uFallOff2;
    vec4 uFallOff3;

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
const float PERIOD = 256.0;   // rows/columns before the hash pattern repeats (must match SnowScene.qml)
const float TAU = 6.2831853;
const float BASE_FREQ = TAU / 64.0;  // uTime wraps every 64 s; all sway/spin frequencies are multiples of this

// Random numbers come from a 256x256 RGB noise texture (images/noise.png), read with
// texelFetch. Neighbouring pixels read the same texel, so this is almost free, and much
// cheaper than ALU hashes on iGPUs (Phase 0 measurement).
vec3 rnd(int x, int y)
{
    return texelFetch(noiseTex, ivec2(x & 255, y & 255), 0).rgb;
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

void main()
{
    vec2 px = qt_TexCoord0 * uResolution;
    vec3 col = background(px);

    for (int i = 0; i < LAYERS; ++i) {
        float occ = pick(uOccupancy, i);
        if (occ <= 0.0)
            continue;

        float cell  = pick(uCell, i);
        float inv   = 1.0 / cell;
        float flake = pick(uFlake, i);
        int   lofs  = i * 61;

        // Horizontal: wind offset, then find the column.
        float x = px.x - pick(uWindOff, i);
        int colW = int(floor(x * inv)) & 255;
        float colRnd = rnd(colW, 255 - i * 13).b;

        // Vertical: the column's speed class and a random per-column phase.
        int cls = int(colRnd * 4.0);
        vec4 fo = i == 0 ? uFallOff0 : (i == 1 ? uFallOff1 : (i == 2 ? uFallOff2 : uFallOff3));
        float y = px.y - pick(fo, cls) + colRnd * cell * PERIOD;
        int rowW = int(floor(y * inv)) & 255;

        vec3 h = rnd(colW + lofs, rowW);               // occupancy, size, jitter x
        if (h.x >= occ)
            continue;
        vec3 h2 = rnd(colW + lofs + 128, rowW + 101);  // jitter y, sway freq, sway phase
        vec3 h3 = rnd(colW + lofs + 64, rowW + 37);    // angle, spin, shape

        float size  = flake * (1.0 + uSizeVar * (h.y * 2.0 - 1.0) * 0.5);
        float swayA = uSwayPx * (flake / pick(uFlake, LAYERS - 1));
        float slack = max(cell - size - 2.0 * swayA, 0.0);

        vec2 local = vec2(fract(x * inv), fract(y * inv)) * cell - 0.5 * cell;
        local -= (vec2(h.z, h2.x) - 0.5) * slack;
        local.x -= swayA * sin(uTime * BASE_FREQ * floor(mix(6.0, 15.0, h2.y)) + h2.z * TAU);

        float ang = h3.x * TAU + uSpin * uTime * BASE_FREQ * floor(mix(-6.0, 7.0, h3.y));
        float c = cos(ang), s = sin(ang);
        vec2 uv = mat2(c, s, -s, c) * local / size + 0.5;

        if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0))))
            continue;

        int shape = chooseShape(h3.z);
        float texPx = float(textureSize(flake0, 0).x);
        float lod = max(log2(texPx / size), 0.0);
        vec4 f = sampleShape(shape, uv, lod) * uTint * pick(uAlpha, i);

        col = f.rgb + col * (1.0 - f.a);
    }

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
