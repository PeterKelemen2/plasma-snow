// SPDX-License-Identifier: GPL-2.0-or-later
//
// Snowflake pixels: one atlas lookup, tinted. Runs only inside the flake quads
// placed by flake.vert. The uniform block must match flake.vert.

#version 440

layout(location = 0) in vec2 vUv;
layout(location = 1) in float vAlpha;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 uFlake;
    vec4 uSwayA;
    vec4 uAlpha;
    vec4 uWind;
    vec4 uFall;
    vec4 uFlowAmp;
    float uCols;
    float uCount;
    vec2 uSpan;
    float uMargin;
    float uTime;
    vec2 uFlowPh;
    float uSizeVar;
    float uSpin;
    vec4 uShapes;
    vec4 uTint;
};

layout(binding = 1) uniform sampler2D flakeTex;   // images/flakes.svg: 4 square tiles in a row

void main()
{
    fragColor = texture(flakeTex, vUv) * uTint * vAlpha;   // premultiplied
}
