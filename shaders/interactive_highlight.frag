#version 460 core

#include <flutter/runtime_effect.glsl>

// 交互式径向发光高光片元着色器
// Uniform 槽位表：
// [0..1]   uSize      绘制区域尺寸（逻辑像素）
// [2..5]   uColor     预乘后的高光颜色（r*a, g*a, b*a, a）
// [6]      uRadius    径向衰减外半径（逻辑像素）
// [7..8]   uPosition  发光中心坐标（逻辑像素）

uniform vec2 uSize;
uniform vec4 uColor;
uniform float uRadius;
uniform vec2 uPosition;

out vec4 fragColor;

void main() {
    vec2 coord = FlutterFragCoord().xy;
    float safeRadius = max(uRadius, 1e-4);
    float dist = distance(coord, uPosition);
    float intensity = smoothstep(safeRadius, safeRadius * 0.5, dist);
    fragColor = uColor * intensity;
}
