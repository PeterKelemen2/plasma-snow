// SPDX-License-Identifier: GPL-2.0-or-later
//
// Background: color plus an optional image (all fill modes), one full-screen pass.
// The snow is drawn on top by flake.vert / flake.frag, one draw per depth layer.
// This pass is the floor of the wallpaper's GPU cost: Qt Quick redraws the whole
// window on every frame, so every pixel is written once per frame anyway.

#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 uResolution;     // item size in px
    vec4 uBgColor;
    vec4 uImgRect;        // image placement in px: x, y, w, h
    float uHasImage;      // 0 / 1
    float uTile;          // 0 / 1
};

layout(binding = 1) uniform sampler2D bgImage;

void main()
{
    vec2 px = qt_TexCoord0 * uResolution;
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
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
