// SPDX-License-Identifier: GPL-2.0-or-later
//
// Background image + procedural snowfall in a single full-screen pass.
//
// Snow model: LAYERS depth layers (index 0 = far, LAYERS-1 = near). Each layer is a
// grid of square cells that scrolls down (fall) and sideways (wind). Each cell holds
// at most one flake. A noise lookup at the (wrapped) cell coordinates decides whether the
// cell is occupied, and gives the flake's position jitter, size, shape, sway and spin.
// Columns belong to one of 11 speed classes, so neighbouring columns fall at different
// speeds.
//
// Motion, from large to small scale:
//  - air flow: a smooth, slowly changing displacement field (two coupled sine waves per
//    layer) moves the lookup position. Neighbouring flakes drift, meander, slow down
//    and speed up together, as in real air, instead of each flake moving on its own.
//    One field is shared by all layers (scaled by depth), because the arithmetic per
//    pixel is what costs: a field per layer took 17 % more GPU time on a UHD 620.
//    It moves along with the wind.
//  - flutter: each flake swings on a pendulum arc (falling-leaf motion): sideways,
//    rising a little at the ends of the swing, and tilting with it.
//  - tumble: with spin on, flakes also turn about an axis in the screen plane, so
//    they look narrower and wider over time.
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
                          // (includes a fixed shift of 61 columns per layer)
    vec4 uFall;           // vertical offset of a speed-1.0 column in texture units,
                          // wrapped to [0, SPEED_PERIOD)
    vec4 uFlowAmp;        // air-flow displacement amplitude in px
    vec2 uFlowPh;         // air-flow wave phases (rad, wrapped on the CPU)

    float uSizeVar;       // 0..1
    float uSwayPx;        // sway amplitude in px at near depth (scaled by layer)
    float uSpin;          // 0 = off, 1 = on
    vec4 uShapes;         // enabled shapes: count, then their atlas tiles (0..2)
    float uFlakeLod;      // log2(atlas tile size in texels)
    vec4 uTint;           // premultiplied flake color

    // background
    vec4 uBgColor;
    vec4 uImgRect;        // image placement in px: x, y, w, h
    float uHasImage;      // 0 / 1
    float uTile;          // 0 / 1
};

layout(binding = 1) uniform sampler2D flakeTex;   // images/flakes.svg: 4 square tiles in a row
layout(binding = 2) uniform sampler2D bgImage;
layout(binding = 3) uniform sampler2D noiseTex;

const int LAYERS = 4;
const float PERIOD = 256.0;   // rows/columns before the noise pattern repeats = noise texture size
const float TAU = 6.2831853;
const float BASE_FREQ = TAU / 64.0;  // uTime wraps every 64 s; all sway/spin frequencies are multiples of this

// Random numbers come from a 256x256 RGB noise texture (images/noise.png), sampled
// with nearest filtering at a position in texture units (one texel per cell).
// For the per-cell values this is cheaper than ALU hashes on iGPUs (Phase 0
// measurement). The caller wraps p to [0, 1).
vec3 rnd(vec2 p)
{
    return textureLod(noiseTex, p, 0.0).rgb;
}

float pick(vec4 v, int i)
{
    return i == 0 ? v.x : (i == 1 ? v.y : (i == 2 ? v.z : v.w));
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

// Draws the flake of an occupied cell over col. c = the pixel's position in the
// grid (texture units, wrapped; its texel is the cell's), h = the cell's first
// noise texel.
vec3 drawFlake(vec3 col, int i, vec2 c, vec3 h)
{
    float cell  = pick(uCell, i);
    float flake = pick(uFlake, i);
    vec3 h2 = rnd(fract(c + vec2(128.0, 101.0) / PERIOD));  // jitter y, sway freq, sway phase

    float size  = flake * (1.0 + uSizeVar * (h.y - 0.5));
    float swayA = uSwayPx * (flake / uFlake.w);
    float slack = max(cell - size - 2.0 * swayA, 0.0);

    vec2 local = (fract(c * PERIOD) - 0.5) * cell;
    local -= (vec2(h.z, h2.x) - 0.5) * slack;

    // Flutter: a pendulum arc. Sideways swing (with a little 3rd harmonic, so it is not
    // a pure sine), and the flake rises at the ends of the swing: cos(2θ) = 1 - 2 sin²θ.
    // |x| <= swayA and |y| <= 0.3 swayA, so the flake stays inside its cell.
    float th = uTime * BASE_FREQ * floor(mix(10.0, 28.0, h2.y)) + h2.z * TAU;
    float sth = sin(th), cth = cos(th);
    float s3 = sth * (3.0 - 4.0 * sth * sth);                    // sin(3θ)
    local.x -= swayA * (0.85 * sth + 0.15 * s3);
    local.y -= swayA * 0.3 * (1.0 - 2.0 * sth * sth);

    // The flake shapes lie inside the circle inscribed in their square, so the rest
    // of the cell is transparent: skip it before the rotation and the 3rd lookup.
    if (dot(local, local) >= 0.25 * size * size)
        return col;

    vec3 h3 = rnd(fract(c + vec2(64.0, 37.0) / PERIOD));    // angle, spin, shape
    // Spin, plus a tilt that follows the swing (the flake leans into its motion).
    float ang = h3.x * TAU + uSpin * uTime * BASE_FREQ * floor(mix(-6.0, 7.0, h3.y))
              + 0.35 * cth * min(swayA / max(size, 1.0), 1.0);
    float cs = cos(ang), sn = sin(ang);
    vec2 q = mat2(cs, sn, -sn, cs) * local / size;          // inside the circle: |q| < 0.5

    // Tumble: turning about the flake's own x axis makes it look narrower in y.
    float tr = fract(h3.x * 17.0);
    float tumble = cos(uTime * BASE_FREQ * floor(mix(3.0, 11.0, tr)) + h3.y * TAU);
    float squash = mix(1.0, 0.45 + 0.55 * abs(tumble), uSpin);
    q.y /= squash;
    if (abs(q.y) >= 0.5)                                    // keep inside the tile
        return col;
    vec2 uv = q + 0.5;

    // One of the enabled shapes; each is a tile of the atlas.
    float n = floor(h3.z * uShapes.x);
    float tile = n < 0.5 ? uShapes.y : (n < 1.5 ? uShapes.z : uShapes.w);
    float lod = max(uFlakeLod - log2(size), 0.0);
    vec4 f = textureLod(flakeTex, vec2((uv.x + tile) * 0.25, uv.y), lod) * uTint * pick(uAlpha, i);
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

    // Stage 0: air flow. One smooth displacement field for all layers (each layer
    // scales it by its depth): two sine waves where the second one bends the first,
    // so the pattern does not look regular. Wavelengths are 1500-3000 px, so a flake
    // is only sheared by a few percent. The CPU moves the phases with the wind and time.
    float s2 = sin(dot(px, vec2(0.0029, -0.0023)) + uFlowPh.y);
    float s1 = sin(dot(px, vec2(0.0011, 0.0031)) + uFlowPh.x + 0.9 * s2);
    vec4 fx = px.x - uFlowAmp * s1;
    vec4 fy = px.y - (0.7 * s2) * uFlowAmp;

    // Stage 1: the column of every layer, and its random value. The texture sampler
    // is the bottleneck here, so the column value comes from a small ALU hash of the
    // (wrapped, whole-number) column index instead of 4 more texture lookups.
    // The CPU shifts each layer's uWind by 61 columns, so the layers use different
    // texel columns.
    vec4 u = fract(fx * uScale - uWind);
    vec4 colRnd = fract(sin(floor(u * PERIOD) + vec4(0.0, 256.0, 512.0, 768.0)) * 43758.5453);

    // Stage 2: the row. Each column has a random phase (colRnd) and falls at one of
    // 11 speeds, 0.75 ... 1.25 = 15/20 ... 25/20. uFall is wrapped to 20 (texture
    // units), so uFall * speed only jumps by whole multiples of 1 when it wraps.
    vec4 speed = 0.75 + 0.05 * floor(colRnd * 11.0);
    vec4 v = fract(fy * uScale + colRnd - uFall * speed);

    // The cell lookups.
    vec3 h0 = rnd(vec2(u.x, v.x));
    vec3 h1 = rnd(vec2(u.y, v.y));
    vec3 h2 = rnd(vec2(u.z, v.z));
    vec3 h3 = rnd(vec2(u.w, v.w));

    // Stage 3: only occupied cells draw a flake (far to near).
    bvec4 hit = lessThan(vec4(h0.x, h1.x, h2.x, h3.x), uOccupancy);
    if (any(hit)) {
        if (hit.x) col = drawFlake(col, 0, vec2(u.x, v.x), h0);
        if (hit.y) col = drawFlake(col, 1, vec2(u.y, v.y), h1);
        if (hit.z) col = drawFlake(col, 2, vec2(u.z, v.z), h2);
        if (hit.w) col = drawFlake(col, 3, vec2(u.w, v.w), h3);
    }

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
